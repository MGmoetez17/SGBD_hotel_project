-------------------- ROLES (the object privileges come in 9b) --------------------
CREATE ROLE R_HOTEL_ADMIN;
CREATE ROLE R_HOTEL_CHEF;
CREATE ROLE R_HOTEL_RECEPT;
CREATE ROLE R_HOTEL_FEMME;

-------------------- PACKAGE --------------------
CREATE OR REPLACE PACKAGE PKG_UTILISATEUR AS
    c_proprietaire CONSTANT VARCHAR2(30) := 'HOTEL';
    c_mdp_initial  CONSTANT VARCHAR2(30) := 'Hotel@2026';

    FUNCTION  role_session RETURN VARCHAR2;
    FUNCTION  authentifier(p_login IN VARCHAR2, p_mdp IN VARCHAR2) RETURN VARCHAR2;

    PROCEDURE creer(p_admin IN VARCHAR2, p_idemploye IN NUMBER, p_login IN VARCHAR2,
                    p_mdp IN VARCHAR2, p_role IN VARCHAR2, p_idutilisateur OUT NUMBER);
    PROCEDURE modifier(p_admin IN VARCHAR2, p_idutilisateur IN NUMBER,
                       p_role IN VARCHAR2 DEFAULT NULL, p_mdp IN VARCHAR2 DEFAULT NULL);
    PROCEDURE supprimer(p_admin IN VARCHAR2, p_idutilisateur IN NUMBER);
    PROCEDURE provisionner_comptes(p_admin IN VARCHAR2);

    FUNCTION  chercher(p_admin IN VARCHAR2, p_login IN VARCHAR2 DEFAULT NULL,
                       p_role IN VARCHAR2 DEFAULT NULL, p_idemploye IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR;
END PKG_UTILISATEUR;
/

CREATE OR REPLACE PACKAGE BODY PKG_UTILISATEUR AS

    ------------------------------------------------------------------
    -- PRIVATE helpers
    ------------------------------------------------------------------
    FUNCTION role_de(p_login VARCHAR2) RETURN VARCHAR2 IS
        v_role UTILISATEUR.Role%TYPE;
    BEGIN
        -- anti-impersonation: a connected Oracle user can only act under his own login
        IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> c_proprietaire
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

    PROCEDURE verifier_admin(p_admin VARCHAR2) IS
    BEGIN
        IF role_de(p_admin) <> 'ADMINISTRATEUR' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_DROIT_INSUFFISANT, p_admin);
        END IF;
    END verifier_admin;

    -- REGEXP_LIKE only works inside SQL, so we wrap it
    FUNCTION correspond(p_val VARCHAR2, p_motif VARCHAR2) RETURN BOOLEAN IS
        v_n NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_n FROM dual WHERE REGEXP_LIKE(p_val, p_motif);
        RETURN v_n = 1;
    END correspond;

    PROCEDURE verifier_login(p_login VARCHAR2) IS
    BEGIN
        IF p_login IS NULL OR NOT correspond(p_login, '^[a-z][a-z0-9_]{2,19}$') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_LOGIN_INVALIDE, p_login);
        END IF;
    END verifier_login;

    PROCEDURE verifier_mdp(p_mdp VARCHAR2) IS
    BEGIN
        IF p_mdp IS NULL OR LENGTH(p_mdp) < 8 OR LENGTH(p_mdp) > 30 OR INSTR(p_mdp, '"') > 0
           OR NOT correspond(p_mdp, '[A-Za-z]') OR NOT correspond(p_mdp, '[0-9]') THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_MOTDEPASSE_FAIBLE);
        END IF;
    END verifier_mdp;

    FUNCTION hash_mdp(p_login VARCHAR2, p_mdp VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN RAWTOHEX(DBMS_OBFUSCATION_TOOLKIT.MD5(
                   input => UTL_RAW.CAST_TO_RAW(LOWER(p_login) || ':' || p_mdp)));
    END hash_mdp;

    FUNCTION role_oracle(p_role VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_role
            WHEN 'ADMINISTRATEUR'       THEN 'R_HOTEL_ADMIN'
            WHEN 'CHEF RECEPTIONNISTE'  THEN 'R_HOTEL_CHEF'
            WHEN 'RECEPTIONNISTE'       THEN 'R_HOTEL_RECEPT'
            WHEN 'FEMME DE CHAMBRE'     THEN 'R_HOTEL_FEMME'
            ELSE NULL
        END;
    END role_oracle;

    FUNCTION db_user_existe(p_login VARCHAR2) RETURN BOOLEAN IS
        v_n NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_n FROM ALL_USERS WHERE USERNAME = UPPER(p_login);
        RETURN v_n > 0;
    END db_user_existe;

    -- creates the real Oracle account (DDL: commits the current transaction)
    PROCEDURE creer_compte_bd(p_login VARCHAR2, p_mdp VARCHAR2, p_role VARCHAR2) IS
        v_user VARCHAR2(30) := DBMS_ASSERT.SIMPLE_SQL_NAME(UPPER(p_login));
    BEGIN
        EXECUTE IMMEDIATE 'CREATE USER ' || v_user || ' IDENTIFIED BY "' || p_mdp || '"';
        EXECUTE IMMEDIATE 'GRANT CONNECT TO ' || v_user;
        EXECUTE IMMEDIATE 'GRANT ' || role_oracle(p_role) || ' TO ' || v_user;
    END creer_compte_bd;

    ------------------------------------------------------------------
    -- PUBLIC
    ------------------------------------------------------------------
    -- used by the triggers of 9b: which application role is the connected Oracle user?
    FUNCTION role_session RETURN VARCHAR2 IS
        v_user VARCHAR2(30) := SYS_CONTEXT('USERENV', 'SESSION_USER');
        v_role UTILISATEUR.Role%TYPE;
    BEGIN
        IF v_user = c_proprietaire THEN
            RETURN 'PROPRIETAIRE';
        END IF;
        SELECT Role INTO v_role FROM UTILISATEUR WHERE Login = LOWER(v_user);
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END role_session;

    -- application login: returns the role, or raises the same error for unknown login / bad password
    FUNCTION authentifier(p_login IN VARCHAR2, p_mdp IN VARCHAR2) RETURN VARCHAR2 IS
        v_role UTILISATEUR.Role%TYPE;
        v_hash VARCHAR2(255) := hash_mdp(p_login, p_mdp);
    BEGIN
        SELECT Role INTO v_role FROM UTILISATEUR
        WHERE Login = LOWER(p_login) AND Mot_de_passe = v_hash;
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_AUTHENTIFICATION);
            RETURN NULL;
    END authentifier;

    PROCEDURE creer(p_admin IN VARCHAR2, p_idemploye IN NUMBER, p_login IN VARCHAR2,
                    p_mdp IN VARCHAR2, p_role IN VARCHAR2, p_idutilisateur OUT NUMBER) IS
        v_login  VARCHAR2(100) := LOWER(TRIM(p_login));
        v_statut EMPLOYE.STATUT%TYPE;
        v_nb     NUMBER;
        v_hash   VARCHAR2(255);
    BEGIN
        verifier_admin(p_admin);
        verifier_login(v_login);
        verifier_mdp(p_mdp);
        IF role_oracle(p_role) IS NULL THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_ROLE_INVALIDE, p_role);
        END IF;

        BEGIN
            SELECT STATUT INTO v_statut FROM EMPLOYE WHERE IdEmploye = p_idemploye;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_EMPLOYE_INTROUVABLE, TO_CHAR(p_idemploye));
        END;
        IF v_statut <> 'ACTIF' THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_EMPLOYE_INTROUVABLE, TO_CHAR(p_idemploye));
        END IF;

        SELECT COUNT(*) INTO v_nb FROM UTILISATEUR WHERE IdEmploye = p_idemploye;
        IF v_nb > 0 THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_EMPLOYE_A_COMPTE, TO_CHAR(p_idemploye));
        END IF;

        -- also protects reserved Oracle accounts (SYS, SYSTEM, HOTEL...)
        SELECT COUNT(*) INTO v_nb FROM UTILISATEUR WHERE Login = v_login;
        IF v_nb > 0 OR db_user_existe(v_login) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_LOGIN_EXISTANT, v_login);
        END IF;

        v_hash := hash_mdp(v_login, p_mdp);
        INSERT INTO UTILISATEUR (IdUtilisateur, IdEmploye, Login, Mot_de_passe, Role)
        VALUES (SEQ_UTILISATEUR.NEXTVAL, p_idemploye, v_login, v_hash, p_role)
        RETURNING IdUtilisateur INTO p_idutilisateur;

        BEGIN
            creer_compte_bd(v_login, p_mdp, p_role);
        EXCEPTION
            WHEN OTHERS THEN
                -- compensation: no application row without its Oracle account
                DELETE FROM UTILISATEUR WHERE IdUtilisateur = p_idutilisateur;
                COMMIT;
                p_idutilisateur := NULL;
                RAISE;
        END;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_UTILISATEUR_CREE, v_login || ' (' || p_role || ')');
    END creer;

    PROCEDURE modifier(p_admin IN VARCHAR2, p_idutilisateur IN NUMBER,
                       p_role IN VARCHAR2 DEFAULT NULL, p_mdp IN VARCHAR2 DEFAULT NULL) IS
        v_login  UTILISATEUR.Login%TYPE;
        v_ancien UTILISATEUR.Role%TYPE;
        v_hash   VARCHAR2(255);
    BEGIN
        verifier_admin(p_admin);

        BEGIN
            SELECT Login, Role INTO v_login, v_ancien
            FROM UTILISATEUR WHERE IdUtilisateur = p_idutilisateur FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_UTILISATEUR_INEXISTANT, TO_CHAR(p_idutilisateur));
        END;

        IF p_role IS NOT NULL AND role_oracle(p_role) IS NULL THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_ROLE_INVALIDE, p_role);
        END IF;
        IF p_mdp IS NOT NULL THEN
            verifier_mdp(p_mdp);
            v_hash := hash_mdp(v_login, p_mdp);
        END IF;

        UPDATE UTILISATEUR
        SET Role = NVL(p_role, Role),
            Mot_de_passe = NVL(v_hash, Mot_de_passe)
        WHERE IdUtilisateur = p_idutilisateur;

        IF db_user_existe(v_login) THEN
            IF p_role IS NOT NULL AND p_role <> v_ancien THEN
                EXECUTE IMMEDIATE 'REVOKE ' || role_oracle(v_ancien) || ' FROM ' || UPPER(v_login);
                EXECUTE IMMEDIATE 'GRANT '  || role_oracle(p_role)   || ' TO '   || UPPER(v_login);
            END IF;
            IF p_mdp IS NOT NULL THEN
                EXECUTE IMMEDIATE 'ALTER USER ' || UPPER(v_login) || ' IDENTIFIED BY "' || p_mdp || '"';
            END IF;
        END IF;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_UTILISATEUR_MODIFIE, v_login);
    END modifier;

    PROCEDURE supprimer(p_admin IN VARCHAR2, p_idutilisateur IN NUMBER) IS
        v_login UTILISATEUR.Login%TYPE;
    BEGIN
        verifier_admin(p_admin);

        BEGIN
            SELECT Login INTO v_login FROM UTILISATEUR WHERE IdUtilisateur = p_idutilisateur;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_UTILISATEUR_INEXISTANT, TO_CHAR(p_idutilisateur));
        END;

        IF v_login = LOWER(p_admin) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_AUTO_SUPPRESSION);
        END IF;

        -- Oracle account first: if the user is still connected the DROP fails and nothing is deleted
        IF db_user_existe(v_login) THEN
            EXECUTE IMMEDIATE 'DROP USER ' || DBMS_ASSERT.SIMPLE_SQL_NAME(UPPER(v_login));
        END IF;
        DELETE FROM UTILISATEUR WHERE IdUtilisateur = p_idutilisateur;

        PKG_MESSAGES.info(PKG_MESSAGES.INF_UTILISATEUR_SUPPRIME, v_login);
    END supprimer;

    -- creates the Oracle accounts of the application users that don't have one yet
    PROCEDURE provisionner_comptes(p_admin IN VARCHAR2) IS
        v_nb NUMBER := 0;
    BEGIN
        verifier_admin(p_admin);
        FOR u IN (SELECT Login, Role FROM UTILISATEUR ORDER BY IdUtilisateur) LOOP
            IF NOT db_user_existe(u.Login) THEN
                creer_compte_bd(u.Login, c_mdp_initial, u.Role);
                v_nb := v_nb + 1;
            END IF;
        END LOOP;
        PKG_MESSAGES.info(PKG_MESSAGES.INF_UTILISATEUR_CREE,
                          v_nb || ' compte(s) Oracle cree(s) avec le mot de passe initial');
    END provisionner_comptes;

    -- the password hash is never returned
    FUNCTION chercher(p_admin IN VARCHAR2, p_login IN VARCHAR2 DEFAULT NULL,
                      p_role IN VARCHAR2 DEFAULT NULL, p_idemploye IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR IS
        v_cur SYS_REFCURSOR;
    BEGIN
        verifier_admin(p_admin);
        OPEN v_cur FOR
            SELECT u.IdUtilisateur, u.Login, u.Role, u.IdEmploye,
                   e.NomEmp || ' ' || e.PrenomEmp AS EMPLOYE, e.POSTE,
                   CASE WHEN EXISTS (SELECT 1 FROM ALL_USERS a WHERE a.USERNAME = UPPER(u.Login))
                        THEN 'O' ELSE 'N' END AS COMPTE_ORACLE
            FROM UTILISATEUR u JOIN EMPLOYE e ON e.IdEmploye = u.IdEmploye
            WHERE (p_login IS NULL OR u.Login LIKE '%' || LOWER(p_login) || '%')
              AND (p_role IS NULL OR u.Role = p_role)
              AND (p_idemploye IS NULL OR u.IdEmploye = p_idemploye)
            ORDER BY u.Login;
        RETURN v_cur;
    END chercher;

END PKG_UTILISATEUR;
/