CREATE OR REPLACE PACKAGE PKG_RESERVATION AS
    PROCEDURE ajouter(p_login IN VARCHAR2, p_idclt IN NUMBER, p_numchambre IN VARCHAR2,
                      p_nbr_personnes IN NUMBER, p_arrivee IN DATE, p_depart IN DATE,
                      p_acompte IN NUMBER, p_numreserv OUT NUMBER);

    PROCEDURE modifier(p_numreserv IN NUMBER, p_login IN VARCHAR2,
                       p_arrivee IN DATE DEFAULT NULL, p_depart IN DATE DEFAULT NULL,
                       p_nbr_personnes IN NUMBER DEFAULT NULL, p_acompte IN NUMBER DEFAULT NULL);

    PROCEDURE annuler(p_numreserv IN NUMBER, p_login IN VARCHAR2);
    PROCEDURE terminer(p_numreserv IN NUMBER, p_login IN VARCHAR2);
    PROCEDURE annuler_non_payees;

    FUNCTION chercher(p_numreserv IN NUMBER DEFAULT NULL, p_idclt IN NUMBER DEFAULT NULL,
                      p_numchambre IN VARCHAR2 DEFAULT NULL,
                      p_date_debut IN DATE DEFAULT NULL, p_date_fin IN DATE DEFAULT NULL)
        RETURN SYS_REFCURSOR;

    PROCEDURE notifier_confirmation(p_numreserv IN NUMBER);
    PROCEDURE envoyer_rappels;
END PKG_RESERVATION;
/

CREATE OR REPLACE PACKAGE BODY PKG_RESERVATION AS

    ------------------------------------------------------------------
    -- PRIVATE helpers (not visible outside the package)
    ------------------------------------------------------------------
        FUNCTION role_de(p_login VARCHAR2) RETURN VARCHAR2 IS
        v_role UTILISATEUR.Role%TYPE;
    BEGIN
        -- a connected Oracle user can only act under his own login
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

    FUNCTION en_service(p_login VARCHAR2) RETURN BOOLEAN IS
        v_n NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_n
        FROM UTILISATEUR u JOIN HORAIRE_TRAVAIL h ON h.IdEmploye = u.IdEmploye
        WHERE u.Login = LOWER(p_login)
          AND TO_NUMBER(TO_CHAR(SYSDATE, 'HH24')) >= h.HEURE_DEBUT
          AND TO_NUMBER(TO_CHAR(SYSDATE, 'HH24')) <  h.HEURE_FIN;
        RETURN v_n > 0;
    END en_service;

    PROCEDURE verifier_droit_saisie(p_login VARCHAR2) IS
        v_role UTILISATEUR.Role%TYPE := role_de(p_login);
    BEGIN
        IF v_role NOT IN ('RECEPTIONNISTE', 'CHEF RECEPTIONNISTE') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_login);
        END IF;
        -- the chef is not bound to hours, the receptionist is
        IF v_role = 'RECEPTIONNISTE' AND NOT en_service(p_login) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_HORS_SERVICE, p_login);
        END IF;
    END verifier_droit_saisie;

    -- a room is free if no CONFIRMEE reservation overlaps the period
    -- (the departure day itself is free for the next arrival)
    FUNCTION est_disponible(p_chambre VARCHAR2, p_arr DATE, p_dep DATE,
                            p_exclu NUMBER DEFAULT NULL) RETURN BOOLEAN IS
        v_nb NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_nb
        FROM RESERVATION
        WHERE NumChambre = p_chambre
          AND STATUT = 'CONFIRMEE'
          AND DATE_ARRIVEE < p_dep
          AND DATE_DEPART  > p_arr
          AND (p_exclu IS NULL OR NumReserv <> p_exclu);
        RETURN v_nb = 0;
    END est_disponible;

    -- all business checks shared by ajouter and modifier; computes the total
    PROCEDURE valider(p_chambre IN VARCHAR2, p_nbr IN NUMBER, p_arr IN DATE, p_dep IN DATE,
                      p_acompte IN NUMBER, p_exclu IN NUMBER, p_total OUT NUMBER) IS
        v_cap    CHAMBRE.CAPACITE%TYPE;
        v_prix   CHAMBRE.PRIX_NUIT%TYPE;
        v_statut CHAMBRE.STATUT%TYPE;
    BEGIN
        BEGIN
            -- FOR UPDATE locks the room row: two receptionists can't book it at the same time
            SELECT CAPACITE, PRIX_NUIT, STATUT INTO v_cap, v_prix, v_statut
            FROM CHAMBRE WHERE NumChambre = p_chambre FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CHAMBRE_INEXISTANTE, p_chambre);
        END;

        IF v_statut = 'MAINTENANCE' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CHAMBRE_MAINTENANCE, p_chambre);
        END IF;

        IF p_arr IS NULL OR p_dep IS NULL OR p_dep <= p_arr THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_AU_MOINS_UNE_NUIT);
        END IF;

        IF p_nbr IS NULL OR p_nbr < 1 OR p_nbr > v_cap THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CAPACITE_DEPASSEE,
                                TO_CHAR(p_nbr) || ' personne(s), capacite ' || v_cap);
        END IF;

        p_total := (p_dep - p_arr) * v_prix;

        IF p_acompte IS NULL OR p_acompte < 0 OR p_acompte > p_total THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_ACOMPTE_INVALIDE, 'total ' || p_total);
        END IF;

        IF NOT est_disponible(p_chambre, p_arr, p_dep, p_exclu) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CHAMBRE_INDISPONIBLE,
                                p_chambre || ' du ' || TO_CHAR(p_arr, 'DD/MM/YYYY') ||
                                ' au ' || TO_CHAR(p_dep, 'DD/MM/YYYY'));
        END IF;
    END valider;

    -- loads and locks one reservation row
    FUNCTION charger(p_numreserv NUMBER) RETURN RESERVATION%ROWTYPE IS
        r RESERVATION%ROWTYPE;
    BEGIN
        SELECT * INTO r FROM RESERVATION WHERE NumReserv = p_numreserv FOR UPDATE;
        RETURN r;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_INEXISTANTE, TO_CHAR(p_numreserv));
    END charger;

    ------------------------------------------------------------------
    -- PUBLIC procedures and functions
    ------------------------------------------------------------------
    PROCEDURE ajouter(p_login IN VARCHAR2, p_idclt IN NUMBER, p_numchambre IN VARCHAR2,
                      p_nbr_personnes IN NUMBER, p_arrivee IN DATE, p_depart IN DATE,
                      p_acompte IN NUMBER, p_numreserv OUT NUMBER) IS
        v_arr   DATE := TRUNC(p_arrivee);
        v_dep   DATE := TRUNC(p_depart);
        v_total NUMBER;
        v_nb    NUMBER;
    BEGIN
        verifier_droit_saisie(p_login);

        SELECT COUNT(*) INTO v_nb FROM CLIENT WHERE IdClt = p_idclt;
        IF v_nb = 0 THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CLIENT_INEXISTANT, TO_CHAR(p_idclt));
        END IF;

        IF v_arr < TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DATE_ARRIVEE_PASSEE);
        END IF;

        valider(p_numchambre, p_nbr_personnes, v_arr, v_dep, p_acompte, NULL, v_total);

        INSERT INTO RESERVATION (NumReserv, IdClt, NumChambre, NbrPersonne, DATE_ARRIVEE,
                                 DATE_DEPART, DATE_RESERVATION, STATUT, MONTANT_TOTAL, MONTANT_RESERV)
        VALUES (SEQ_RESERVATION.NEXTVAL, p_idclt, p_numchambre, p_nbr_personnes, v_arr,
                v_dep, SYSDATE, 'CONFIRMEE', v_total, p_acompte)
        RETURNING NumReserv INTO p_numreserv;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_AJOUTEE,
                          'No ' || p_numreserv || ', total ' || v_total);
        notifier_confirmation(p_numreserv);
    END ajouter;

    PROCEDURE modifier(p_numreserv IN NUMBER, p_login IN VARCHAR2,
                       p_arrivee IN DATE DEFAULT NULL, p_depart IN DATE DEFAULT NULL,
                       p_nbr_personnes IN NUMBER DEFAULT NULL, p_acompte IN NUMBER DEFAULT NULL) IS
        r         RESERVATION%ROWTYPE;
        v_arr     DATE;
        v_dep     DATE;
        v_nbr     NUMBER;
        v_acompte NUMBER;
        v_total   NUMBER;
    BEGIN
        verifier_droit_saisie(p_login);
        r := charger(p_numreserv);

        IF r.STATUT <> 'CONFIRMEE' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_NON_MODIFIABLE, r.STATUT);
        END IF;

        -- NULL parameter = keep the current value
        v_arr     := NVL(TRUNC(p_arrivee), r.DATE_ARRIVEE);
        v_dep     := NVL(TRUNC(p_depart),  r.DATE_DEPART);
        v_nbr     := NVL(p_nbr_personnes,  r.NbrPersonne);
        v_acompte := NVL(p_acompte,        r.MONTANT_RESERV);

        IF v_arr <> r.DATE_ARRIVEE AND v_arr < TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DATE_ARRIVEE_PASSEE);
        END IF;

        -- re-checks capacity, deposit and availability (excluding this reservation itself)
        valider(r.NumChambre, v_nbr, v_arr, v_dep, v_acompte, p_numreserv, v_total);

        UPDATE RESERVATION
        SET DATE_ARRIVEE = v_arr, DATE_DEPART = v_dep, NbrPersonne = v_nbr,
            MONTANT_RESERV = v_acompte, MONTANT_TOTAL = v_total
        WHERE NumReserv = p_numreserv;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_MODIFIEE,
                          'No ' || p_numreserv || ', nouveau total ' || v_total);
    END modifier;

    PROCEDURE annuler(p_numreserv IN NUMBER, p_login IN VARCHAR2) IS
        r RESERVATION%ROWTYPE;
    BEGIN
        -- manual cancellation: chef receptionniste only
        IF role_de(p_login) <> 'CHEF RECEPTIONNISTE' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_login);
        END IF;

        r := charger(p_numreserv);

        IF r.STATUT <> 'CONFIRMEE' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_NON_MODIFIABLE, r.STATUT);
        END IF;

        -- cancellation condition: the client must inform before the arrival day
        IF r.DATE_ARRIVEE <= TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_NON_MODIFIABLE,
                                'annulation impossible: arrivee aujourd''hui ou sejour commence');
        END IF;

        UPDATE RESERVATION SET STATUT = 'ANNULEE' WHERE NumReserv = p_numreserv;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_ANNULEE, 'No ' || p_numreserv);
    END annuler;

    PROCEDURE terminer(p_numreserv IN NUMBER, p_login IN VARCHAR2) IS
        r RESERVATION%ROWTYPE;
    BEGIN
        verifier_droit_saisie(p_login);
        r := charger(p_numreserv);

        IF r.STATUT <> 'CONFIRMEE' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_NON_MODIFIABLE, r.STATUT);
        END IF;
        IF r.DATE_ARRIVEE > TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_NON_MODIFIABLE, 'sejour pas encore commence');
        END IF;

        UPDATE RESERVATION SET STATUT = 'TERMINEE' WHERE NumReserv = p_numreserv;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_MODIFIEE, 'sejour termine, No ' || p_numreserv);
    END terminer;

    -- automatic cancellation: arrival day reached and deposit still unpaid (0)
    PROCEDURE annuler_non_payees IS
    BEGIN
        UPDATE RESERVATION
        SET STATUT = 'ANNULEE'
        WHERE STATUT = 'CONFIRMEE'
          AND TRUNC(DATE_ARRIVEE) = TRUNC(SYSDATE)
          AND MONTANT_RESERV = 0;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_ANNULEE,
                          SQL%ROWCOUNT || ' reservation(s) non payee(s) annulee(s) automatiquement');
    END annuler_non_payees;

    FUNCTION chercher(p_numreserv IN NUMBER DEFAULT NULL, p_idclt IN NUMBER DEFAULT NULL,
                      p_numchambre IN VARCHAR2 DEFAULT NULL,
                      p_date_debut IN DATE DEFAULT NULL, p_date_fin IN DATE DEFAULT NULL)
        RETURN SYS_REFCURSOR IS
        v_cur SYS_REFCURSOR;
    BEGIN
        IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'HOTEL'
           AND role_de(SYS_CONTEXT('USERENV', 'SESSION_USER')) = 'RECEPTIONNISTE'
           AND NOT en_service(SYS_CONTEXT('USERENV', 'SESSION_USER')) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_HORS_SERVICE);
        END IF;
        OPEN v_cur FOR
            SELECT r.NumReserv, c.NomClt, c.PrenomClt, r.NumChambre, r.NbrPersonne,
                   r.DATE_ARRIVEE, r.DATE_DEPART, r.STATUT, r.MONTANT_TOTAL, r.MONTANT_RESERV
            FROM RESERVATION r
            JOIN CLIENT c ON c.IdClt = r.IdClt
            WHERE (p_numreserv  IS NULL OR r.NumReserv   = p_numreserv)
              AND (p_idclt      IS NULL OR r.IdClt       = p_idclt)
              AND (p_numchambre IS NULL OR r.NumChambre  = p_numchambre)
              AND (p_date_debut IS NULL OR r.DATE_DEPART  >= p_date_debut)
              AND (p_date_fin   IS NULL OR r.DATE_ARRIVEE <= p_date_fin)
            ORDER BY r.DATE_ARRIVEE DESC;
        RETURN v_cur;
    END chercher;

    -- simulated notification (a real e-mail would need UTL_SMTP and a mail server)
       PROCEDURE notifier_confirmation(p_numreserv IN NUMBER) IS
        v_idclt   RESERVATION.IdClt%TYPE;
        v_nom     CLIENT.NomClt%TYPE;
        v_contact VARCHAR2(100);
        v_chambre RESERVATION.NumChambre%TYPE;
        v_arr     DATE;
        v_dep     DATE;
        v_msg     VARCHAR2(400);
    BEGIN
        SELECT r.IdClt, c.NomClt, NVL(c.EmailClt, NVL(c.TelClt, 'contact inconnu')),
               r.NumChambre, r.DATE_ARRIVEE, r.DATE_DEPART
        INTO v_idclt, v_nom, v_contact, v_chambre, v_arr, v_dep
        FROM RESERVATION r JOIN CLIENT c ON c.IdClt = r.IdClt
        WHERE r.NumReserv = p_numreserv;

        v_msg := 'Reservation confirmee: chambre ' || v_chambre || ' du ' ||
                 TO_CHAR(v_arr, 'DD/MM/YYYY') || ' au ' || TO_CHAR(v_dep, 'DD/MM/YYYY');

        INSERT INTO NOTIFICATION (IdNotif, DATE_ENVOI, TYPE_NOTIF, NumReserv, IdClt, DESTINATAIRE, MESSAGE)
        VALUES (SEQ_NOTIF.NEXTVAL, SYSDATE, 'CONFIRMATION', p_numreserv, v_idclt, v_contact, v_msg);

        PKG_MESSAGES.info(PKG_MESSAGES.INF_NOTIF_CONFIRMATION, v_nom || ' <' || v_contact || '> : ' || v_msg);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_RESERV_INEXISTANTE, TO_CHAR(p_numreserv));
    END notifier_confirmation;

    -- one reminder per confirmed reservation arriving tomorrow (never twice)
    PROCEDURE envoyer_rappels IS
        v_nb NUMBER := 0;
    BEGIN
        FOR x IN (SELECT r.NumReserv, r.IdClt, c.NomClt, NVL(c.EmailClt, NVL(c.TelClt, 'contact inconnu')) contact,
                         r.NumChambre
                  FROM RESERVATION r JOIN CLIENT c ON c.IdClt = r.IdClt
                  WHERE r.STATUT = 'CONFIRMEE'
                    AND TRUNC(r.DATE_ARRIVEE) = TRUNC(SYSDATE) + 1
                    AND NOT EXISTS (SELECT 1 FROM NOTIFICATION n
                                    WHERE n.NumReserv = r.NumReserv AND n.TYPE_NOTIF = 'RAPPEL')) LOOP
            INSERT INTO NOTIFICATION (IdNotif, DATE_ENVOI, TYPE_NOTIF, NumReserv, IdClt, DESTINATAIRE, MESSAGE)
            VALUES (SEQ_NOTIF.NEXTVAL, SYSDATE, 'RAPPEL', x.NumReserv, x.IdClt, x.contact,
                    'Rappel: votre arrivee est prevue demain, chambre ' || x.NumChambre);
            v_nb := v_nb + 1;
        END LOOP;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_NOTIF_RAPPEL, v_nb || ' rappel(s) enregistre(s)');
    END envoyer_rappels;

   

END PKG_RESERVATION;
/