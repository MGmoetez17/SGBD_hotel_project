CREATE OR REPLACE PACKAGE PKG_MESSAGES AS
    -- ===== Error codes (used by the other packages) =====
    -- Reservations
    ERR_CHAMBRE_INEXISTANTE    CONSTANT NUMBER := 1;
    ERR_CLIENT_INEXISTANT      CONSTANT NUMBER := 2;
    ERR_DATE_ARRIVEE_PASSEE    CONSTANT NUMBER := 3;
    ERR_AU_MOINS_UNE_NUIT      CONSTANT NUMBER := 4;
    ERR_CAPACITE_DEPASSEE      CONSTANT NUMBER := 5;
    ERR_CHAMBRE_INDISPONIBLE   CONSTANT NUMBER := 6;
    ERR_ACOMPTE_INVALIDE       CONSTANT NUMBER := 7;
    ERR_RESERV_INEXISTANTE     CONSTANT NUMBER := 8;
    ERR_RESERV_NON_MODIFIABLE  CONSTANT NUMBER := 9;
    ERR_DROIT_INSUFFISANT      CONSTANT NUMBER := 10;
    ERR_CHAMBRE_MAINTENANCE    CONSTANT NUMBER := 11;
    -- Cleaning
    ERR_NETTOYAGE_INEXISTANT   CONSTANT NUMBER := 20;
    ERR_EMPLOYE_INVALIDE       CONSTANT NUMBER := 21;
    ERR_MAX_CHAMBRES_DEMIJ     CONSTANT NUMBER := 22;
    ERR_OBSERVATION_REQUISE    CONSTANT NUMBER := 23;
    ERR_ETAT_INVALIDE          CONSTANT NUMBER := 24;
    ERR_MODIF_AUTRE_JOUR       CONSTANT NUMBER := 25;
    ERR_NETTOYAGE_ANNULE       CONSTANT NUMBER := 26;
    ERR_DATE_NETTOYAGE_PASSEE  CONSTANT NUMBER := 27;
    ERR_CHAMP_NON_MODIFIABLE   CONSTANT NUMBER := 28;
    ERR_SUPPRESSION_INTERDITE  CONSTANT NUMBER := 29;
    
    -- Users / privileges
    ERR_LOGIN_EXISTANT         CONSTANT NUMBER := 30;
    ERR_UTILISATEUR_INEXISTANT CONSTANT NUMBER := 31;
    ERR_ROLE_INVALIDE          CONSTANT NUMBER := 32;
    ERR_MOTDEPASSE_FAIBLE      CONSTANT NUMBER := 33;
    ERR_LOGIN_INVALIDE         CONSTANT NUMBER := 34;
    ERR_AUTHENTIFICATION       CONSTANT NUMBER := 35;
    ERR_EMPLOYE_A_COMPTE       CONSTANT NUMBER := 36;
    ERR_EMPLOYE_INTROUVABLE    CONSTANT NUMBER := 37;
    ERR_AUTO_SUPPRESSION       CONSTANT NUMBER := 38;


    ERR_CLIENT_DOUBLON         CONSTANT NUMBER := 40;
    ERR_TRANSITION_STATUT      CONSTANT NUMBER := 41;

    ERR_DEMI_JOURNEE_INVALIDE  CONSTANT NUMBER := 50;
    ERR_HORS_SERVICE           CONSTANT NUMBER := 51;
    ERR_ANNULATION_CHEF_SEUL   CONSTANT NUMBER := 52;
    -- ===== Info codes =====
    INF_RESERV_AJOUTEE         CONSTANT NUMBER := 101;
    INF_RESERV_MODIFIEE        CONSTANT NUMBER := 102;
    INF_RESERV_ANNULEE         CONSTANT NUMBER := 103;
    INF_NOTIF_CONFIRMATION     CONSTANT NUMBER := 104;
    INF_NOTIF_RAPPEL           CONSTANT NUMBER := 105;
    INF_NETTOYAGE_AJOUTE       CONSTANT NUMBER := 201;
    INF_NETTOYAGE_MODIFIE      CONSTANT NUMBER := 202;
    INF_NETTOYAGE_ANNULE       CONSTANT NUMBER := 203;
    INF_UTILISATEUR_CREE       CONSTANT NUMBER := 301;
    INF_UTILISATEUR_MODIFIE    CONSTANT NUMBER := 302;
    INF_UTILISATEUR_SUPPRIME   CONSTANT NUMBER := 303;

    FUNCTION  get_message(p_code NUMBER) RETURN VARCHAR2;
    PROCEDURE erreur(p_code NUMBER, p_detail VARCHAR2 DEFAULT NULL);
    PROCEDURE info  (p_code NUMBER, p_detail VARCHAR2 DEFAULT NULL);
END PKG_MESSAGES;
/

CREATE OR REPLACE PACKAGE BODY PKG_MESSAGES AS

    FUNCTION get_message(p_code NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
            WHEN 1   THEN 'Chambre inexistante.'
            WHEN 2   THEN 'Client inexistant.'
            WHEN 3   THEN 'La date d''arrivee doit etre superieure ou egale a la date du jour.'
            WHEN 4   THEN 'La reservation doit comporter au moins une nuitee.'
            WHEN 5   THEN 'Le nombre de personnes depasse la capacite de la chambre.'
            WHEN 6   THEN 'La chambre n''est pas disponible pour cette periode.'
            WHEN 7   THEN 'Acompte invalide: il est obligatoire et ne peut depasser le montant total.'
            WHEN 8   THEN 'Reservation inexistante.'
            WHEN 9   THEN 'Seule une reservation CONFIRMEE peut etre modifiee ou annulee.'
            WHEN 10  THEN 'Droit insuffisant pour cette operation.'
            WHEN 11  THEN 'La chambre est en maintenance.'
            WHEN 20  THEN 'Nettoyage inexistant.'
            WHEN 21  THEN 'Employe inexistant, inactif ou non femme de chambre.'
            WHEN 22  THEN 'Maximum 5 chambres par employe et par demi-journee.'
            WHEN 23  THEN 'Une observation est obligatoire pour un deuxieme nettoyage le meme jour.'
            WHEN 24  THEN 'Changement d''etat invalide (PROGRAMMER -> ENCOURS -> TERMINER).'
            WHEN 25  THEN 'Modification possible uniquement le jour meme du nettoyage.'
            WHEN 26  THEN 'Ce nettoyage est deja annule.'
            WHEN 27  THEN 'La date de nettoyage ne peut pas etre dans le passe.'
            WHEN 28  THEN 'Seuls le nombre, l''etat et l''observation peuvent etre modifies.'
            WHEN 29  THEN 'Suppression physique interdite: utilisez l''annulation logique.'
            WHEN 30  THEN 'Ce login existe deja.'
            WHEN 31  THEN 'Utilisateur inexistant.'
            WHEN 32  THEN 'Role invalide.'
            WHEN 33  THEN 'Mot de passe invalide: 8 a 30 caracteres, au moins une lettre et un chiffre, sans guillemets.'
            WHEN 34  THEN 'Login invalide: 3 a 20 caracteres (minuscules, chiffres, _), commence par une lettre.'
            WHEN 35  THEN 'Login ou mot de passe incorrect.'
            WHEN 36  THEN 'Cet employe possede deja un compte.'
            WHEN 37  THEN 'Employe inexistant ou inactif.'
            WHEN 38  THEN 'Vous ne pouvez pas supprimer votre propre compte.'
            WHEN 40  THEN 'Ce client existe deja (meme nom et prenom).'
            WHEN 41  THEN 'Transition de statut invalide: une reservation CONFIRMEE peut devenir TERMINEE ou ANNULEE uniquement.'
            WHEN 50  THEN 'Demi-journee invalide (MATIN ou APRES_MIDI).'
            WHEN 51  THEN 'Operation refusee: vous etes en dehors de vos heures de travail.'
            WHEN 52  THEN 'Seul le chef peut annuler une reservation manuellement.'
            WHEN 101 THEN 'Reservation ajoutee avec succes.'
            WHEN 102 THEN 'Reservation modifiee avec succes.'
            WHEN 103 THEN 'Reservation annulee avec succes.'
            WHEN 104 THEN 'Notification de confirmation envoyee au client.'
            WHEN 105 THEN 'Notification de rappel envoyee au client.'
            WHEN 201 THEN 'Nettoyage ajoute avec succes.'
            WHEN 202 THEN 'Nettoyage modifie avec succes.'
            WHEN 203 THEN 'Nettoyage annule avec succes.'
            WHEN 301 THEN 'Utilisateur cree avec succes.'
            WHEN 302 THEN 'Utilisateur modifie avec succes.'
            WHEN 303 THEN 'Utilisateur supprime avec succes.'
            ELSE 'Message inconnu (code ' || p_code || ').'
        END;
    END get_message;

    PROCEDURE erreur(p_code NUMBER, p_detail VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(-20000 - p_code,
            get_message(p_code) || CASE WHEN p_detail IS NOT NULL THEN ' (' || p_detail || ')' END);
    END erreur;

    PROCEDURE info(p_code NUMBER, p_detail VARCHAR2 DEFAULT NULL) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(get_message(p_code) ||
            CASE WHEN p_detail IS NOT NULL THEN ' (' || p_detail || ')' END);
    END info;

END PKG_MESSAGES;
/