CREATE OR REPLACE PACKAGE PKG_NETTOYAGE AS
    PROCEDURE ajouter(p_login IN VARCHAR2, p_numchambre IN VARCHAR2, p_idemploye IN NUMBER,
                      p_date IN DATE, p_demi_journee IN VARCHAR2,
                      p_idnettoyage OUT NUMBER, p_observation IN VARCHAR2 DEFAULT NULL);

    PROCEDURE modifier(p_idnettoyage IN NUMBER, p_login IN VARCHAR2,
                       p_nombre IN NUMBER DEFAULT NULL, p_etat IN VARCHAR2 DEFAULT NULL,
                       p_observation IN VARCHAR2 DEFAULT NULL);

    PROCEDURE annuler(p_idnettoyage IN NUMBER, p_login IN VARCHAR2);

    PROCEDURE generer_planning(p_login IN VARCHAR2, p_date IN DATE,
                               p_demi_journee IN VARCHAR2 DEFAULT 'MATIN');

    FUNCTION chercher(p_login IN VARCHAR2, p_numchambre IN VARCHAR2 DEFAULT NULL,
                      p_date_debut IN DATE DEFAULT NULL, p_date_fin IN DATE DEFAULT NULL,
                      p_idemploye IN NUMBER DEFAULT NULL, p_inclure_annules IN VARCHAR2 DEFAULT 'N')
        RETURN SYS_REFCURSOR;

    FUNCTION nombre_nettoyages(p_numchambre IN VARCHAR2 DEFAULT NULL,
                               p_date_debut IN DATE DEFAULT NULL,
                               p_date_fin IN DATE DEFAULT NULL) RETURN NUMBER;
END PKG_NETTOYAGE;
/

CREATE OR REPLACE PACKAGE BODY PKG_NETTOYAGE AS

    ------------------------------------------------------------------
    -- PRIVATE helpers
    ------------------------------------------------------------------
        FUNCTION role_de(p_login VARCHAR2) RETURN VARCHAR2 IS
        v_role UTILISATEUR.Role%TYPE;
    BEGIN
        IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HOTEL'
           AND UPPER(p_login) <> SYS_CONTEXT('USERENV', 'SESSION_USER') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, 'identite non conforme');
        END IF;
        SELECT Role INTO v_role FROM UTILISATEUR WHERE Login = LOWER(p_login);
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_UTILISATEUR_INEXISTANT, p_login);
            RETURN NULL;
    END role_de;

    FUNCTION employe_de(p_login VARCHAR2) RETURN NUMBER IS
        v_id UTILISATEUR.IdEmploye%TYPE;
    BEGIN
        SELECT IdEmploye INTO v_id FROM UTILISATEUR WHERE Login = p_login;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_UTILISATEUR_INEXISTANT, p_login);
            RETURN NULL;
    END employe_de;

    PROCEDURE verifier_droit_gestion(p_login VARCHAR2) IS
    BEGIN
        IF role_de(p_login) NOT IN ('CHEF RECEPTIONNISTE', 'ADMINISTRATEUR') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_login);
        END IF;
    END verifier_droit_gestion;

    FUNCTION charger(p_id NUMBER) RETURN NETTOYAGE%ROWTYPE IS
        r NETTOYAGE%ROWTYPE;
    BEGIN
        SELECT * INTO r FROM NETTOYAGE WHERE IdNettoyage = p_id FOR UPDATE;
        RETURN r;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_NETTOYAGE_INEXISTANT, TO_CHAR(p_id));
    END charger;

    ------------------------------------------------------------------
    -- PUBLIC
    ------------------------------------------------------------------
    PROCEDURE ajouter(p_login IN VARCHAR2, p_numchambre IN VARCHAR2, p_idemploye IN NUMBER,
                      p_date IN DATE, p_demi_journee IN VARCHAR2,
                      p_idnettoyage OUT NUMBER, p_observation IN VARCHAR2 DEFAULT NULL) IS
        v_nb     NUMBER;
        v_poste  EMPLOYE.POSTE%TYPE;
        v_statut EMPLOYE.STATUT%TYPE;
    BEGIN
        verifier_droit_gestion(p_login);

        IF TRUNC(p_date) < TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DATE_NETTOYAGE_PASSEE);
        END IF;

        IF p_demi_journee NOT IN ('MATIN', 'APRES_MIDI') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DEMI_JOURNEE_INVALIDE, p_demi_journee);
        END IF;

        SELECT COUNT(*) INTO v_nb FROM CHAMBRE WHERE NumChambre = p_numchambre;
        IF v_nb = 0 THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CHAMBRE_INEXISTANTE, p_numchambre);
        END IF;

        BEGIN
            SELECT POSTE, STATUT INTO v_poste, v_statut FROM EMPLOYE WHERE IdEmploye = p_idemploye;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_EMPLOYE_INVALIDE, TO_CHAR(p_idemploye));
        END;
        IF v_poste <> 'Femme de chambre' OR v_statut <> 'ACTIF' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_EMPLOYE_INVALIDE, TO_CHAR(p_idemploye));
        END IF;

        -- the "max 5 rooms per half-day" and "reason for a 2nd cleaning" rules
        -- are enforced by the trigger TRG_NETTOYAGE_REGLES
        INSERT INTO NETTOYAGE (IdNettoyage, NumChambre, IdEmploye, DATE_NETTOYAGE, DEMI_JOURNEE,
                               NOMBRE_NETTOYAGES, OBSERVATION, EtatNet, ANNULE)
        VALUES (SEQ_NETTOYAGE.NEXTVAL, p_numchambre, p_idemploye, TRUNC(p_date), p_demi_journee,
                1, p_observation, 'PROGRAMMER', 'N')
        RETURNING IdNettoyage INTO p_idnettoyage;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_NETTOYAGE_AJOUTE,
                          'No ' || p_idnettoyage || ', chambre ' || p_numchambre);
    END ajouter;

    PROCEDURE modifier(p_idnettoyage IN NUMBER, p_login IN VARCHAR2,
                       p_nombre IN NUMBER DEFAULT NULL, p_etat IN VARCHAR2 DEFAULT NULL,
                       p_observation IN VARCHAR2 DEFAULT NULL) IS
        r        NETTOYAGE%ROWTYPE;
        v_role   UTILISATEUR.Role%TYPE;
        v_nombre NUMBER;
        v_etat   NETTOYAGE.EtatNet%TYPE;
        v_obs    NETTOYAGE.OBSERVATION%TYPE;
    BEGIN
        v_role := role_de(p_login);
        r := charger(p_idnettoyage);

        IF r.ANNULE = 'O' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_NETTOYAGE_ANNULE, TO_CHAR(p_idnettoyage));
        END IF;

        -- same-day modification only
        IF TRUNC(r.DATE_NETTOYAGE) <> TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_MODIF_AUTRE_JOUR,
                                TO_CHAR(r.DATE_NETTOYAGE, 'DD/MM/YYYY'));
        END IF;

        IF v_role = 'FEMME DE CHAMBRE' THEN
            -- a housekeeper: her own cleanings, state only
            IF r.IdEmploye <> employe_de(p_login) OR p_nombre IS NOT NULL OR p_observation IS NOT NULL THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_login);
            END IF;
        ELSIF v_role NOT IN ('CHEF RECEPTIONNISTE', 'ADMINISTRATEUR') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_login);
        END IF;

        v_nombre := NVL(p_nombre, r.NOMBRE_NETTOYAGES);
        v_etat   := NVL(p_etat, r.EtatNet);
        v_obs    := NVL(p_observation, r.OBSERVATION);

        IF v_nombre > 1 AND v_obs IS NULL THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_OBSERVATION_REQUISE);
        END IF;

        -- the state flow (PROGRAMMER -> ENCOURS -> TERMINER) is checked by TRG_NETTOYAGE_MODIF
        UPDATE NETTOYAGE
        SET NOMBRE_NETTOYAGES = v_nombre, EtatNet = v_etat, OBSERVATION = v_obs
        WHERE IdNettoyage = p_idnettoyage;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_NETTOYAGE_MODIFIE, 'No ' || p_idnettoyage);
    END modifier;

    -- logical cancellation: the row stays, ANNULE becomes 'O'
    PROCEDURE annuler(p_idnettoyage IN NUMBER, p_login IN VARCHAR2) IS
        r NETTOYAGE%ROWTYPE;
    BEGIN
        verifier_droit_gestion(p_login);
        r := charger(p_idnettoyage);

        IF r.ANNULE = 'O' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_NETTOYAGE_ANNULE, TO_CHAR(p_idnettoyage));
        END IF;
        IF r.EtatNet = 'TERMINER' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_ETAT_INVALIDE, 'nettoyage deja termine');
        END IF;

        UPDATE NETTOYAGE SET ANNULE = 'O' WHERE IdNettoyage = p_idnettoyage;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_NETTOYAGE_ANNULE, 'No ' || p_idnettoyage);
    END annuler;

    -- every room must be cleaned at least once a day: plans the rooms that have no cleaning yet,
    -- giving each one to the least loaded active housekeeper (under 5 rooms for the half-day)
    PROCEDURE generer_planning(p_login IN VARCHAR2, p_date IN DATE,
                               p_demi_journee IN VARCHAR2 DEFAULT 'MATIN') IS
        v_emp  NUMBER;
        v_cree NUMBER := 0;
    BEGIN
        verifier_droit_gestion(p_login);
        IF TRUNC(p_date) < TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DATE_NETTOYAGE_PASSEE);
        END IF;
        IF p_demi_journee NOT IN ('MATIN', 'APRES_MIDI') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DEMI_JOURNEE_INVALIDE, p_demi_journee);
        END IF;

        FOR r IN (SELECT c.NumChambre FROM CHAMBRE c
                  WHERE NOT EXISTS (SELECT 1 FROM NETTOYAGE n
                                    WHERE n.NumChambre = c.NumChambre
                                      AND TRUNC(n.DATE_NETTOYAGE) = TRUNC(p_date)
                                      AND n.ANNULE = 'N')
                  ORDER BY c.NumChambre) LOOP
            BEGIN
                SELECT IdEmploye INTO v_emp FROM (
                    SELECT e.IdEmploye,
                           (SELECT COUNT(DISTINCT n.NumChambre) FROM NETTOYAGE n
                            WHERE n.IdEmploye = e.IdEmploye
                              AND TRUNC(n.DATE_NETTOYAGE) = TRUNC(p_date)
                              AND n.DEMI_JOURNEE = p_demi_journee
                              AND n.ANNULE = 'N') nb
                    FROM EMPLOYE e
                    WHERE e.POSTE = 'Femme de chambre' AND e.STATUT = 'ACTIF'
                    ORDER BY nb, e.IdEmploye)
                WHERE nb < 5 AND ROWNUM = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN v_emp := NULL;   -- everybody is full
            END;
            EXIT WHEN v_emp IS NULL;

            INSERT INTO NETTOYAGE (IdNettoyage, NumChambre, IdEmploye, DATE_NETTOYAGE, DEMI_JOURNEE,
                                   NOMBRE_NETTOYAGES, OBSERVATION, EtatNet, ANNULE)
            VALUES (SEQ_NETTOYAGE.NEXTVAL, r.NumChambre, v_emp, TRUNC(p_date), p_demi_journee,
                    1, NULL, 'PROGRAMMER', 'N');
            v_cree := v_cree + 1;
        END LOOP;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_NETTOYAGE_AJOUTE,
                          v_cree || ' nettoyage(s) planifie(s) pour le ' || TO_CHAR(p_date, 'DD/MM/YYYY'));
    END generer_planning;

    FUNCTION chercher(p_login IN VARCHAR2, p_numchambre IN VARCHAR2 DEFAULT NULL,
                      p_date_debut IN DATE DEFAULT NULL, p_date_fin IN DATE DEFAULT NULL,
                      p_idemploye IN NUMBER DEFAULT NULL, p_inclure_annules IN VARCHAR2 DEFAULT 'N')
        RETURN SYS_REFCURSOR IS
        v_cur SYS_REFCURSOR;
        v_emp NUMBER := p_idemploye;
    BEGIN
        -- a housekeeper only sees her own cleanings
        IF role_de(p_login) = 'FEMME DE CHAMBRE' THEN
            v_emp := employe_de(p_login);
        END IF;

        OPEN v_cur FOR
            SELECT n.IdNettoyage, n.NumChambre, n.DATE_NETTOYAGE, n.DEMI_JOURNEE,
                   e.NomEmp || ' ' || e.PrenomEmp AS EMPLOYE,
                   n.NOMBRE_NETTOYAGES, n.EtatNet, n.OBSERVATION, n.ANNULE
            FROM NETTOYAGE n JOIN EMPLOYE e ON e.IdEmploye = n.IdEmploye
            WHERE (p_numchambre IS NULL OR n.NumChambre = p_numchambre)
              AND (p_date_debut IS NULL OR n.DATE_NETTOYAGE >= TRUNC(p_date_debut))
              AND (p_date_fin   IS NULL OR n.DATE_NETTOYAGE <  TRUNC(p_date_fin) + 1)
              AND (v_emp        IS NULL OR n.IdEmploye = v_emp)
              AND (p_inclure_annules = 'O' OR n.ANNULE = 'N')
            ORDER BY n.DATE_NETTOYAGE DESC, n.NumChambre;
        RETURN v_cur;
    END chercher;

    -- number of cleanings actually done (state TERMINER, not cancelled)
    FUNCTION nombre_nettoyages(p_numchambre IN VARCHAR2 DEFAULT NULL,
                               p_date_debut IN DATE DEFAULT NULL,
                               p_date_fin IN DATE DEFAULT NULL) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT NVL(SUM(NOMBRE_NETTOYAGES), 0) INTO v_total
        FROM NETTOYAGE
        WHERE EtatNet = 'TERMINER' AND ANNULE = 'N'
          AND (p_numchambre IS NULL OR NumChambre = p_numchambre)
          AND (p_date_debut IS NULL OR DATE_NETTOYAGE >= TRUNC(p_date_debut))
          AND (p_date_fin   IS NULL OR DATE_NETTOYAGE <  TRUNC(p_date_fin) + 1);
        RETURN v_total;
    END nombre_nettoyages;

END PKG_NETTOYAGE;
/