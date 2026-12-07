SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR junk NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT ============================================================
PROMPT  0. ETAT DE LA BASE
PROMPT ============================================================
SELECT 'EMPLOYE' t, COUNT(*) n FROM EMPLOYE UNION ALL
SELECT 'UTILISATEUR', COUNT(*) FROM UTILISATEUR UNION ALL
SELECT 'CLIENT', COUNT(*) FROM CLIENT UNION ALL
SELECT 'CHAMBRE', COUNT(*) FROM CHAMBRE UNION ALL
SELECT 'EQUIPEMENT', COUNT(*) FROM EQUIPEMENT UNION ALL
SELECT 'CHAMBRE_EQUIPEMENT', COUNT(*) FROM CHAMBRE_EQUIPEMENT UNION ALL
SELECT 'RESERVATION', COUNT(*) FROM RESERVATION UNION ALL
SELECT 'MOUVEMENTS_RESERVATION', COUNT(*) FROM MOUVEMENTS_RESERVATION UNION ALL
SELECT 'NETTOYAGE', COUNT(*) FROM NETTOYAGE UNION ALL
SELECT 'NOTIFICATION', COUNT(*) FROM NOTIFICATION;

PROMPT ============================================================
PROMPT  1. CLIENTS : doublon et validation telephone/email
PROMPT ============================================================
PROMPT 1.1 Doublon (meme nom et prenom, casse differente) : erreur attendue ORA-20040
BEGIN
    INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','ben salah','AHMED',NULL,NULL);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 1.2 Email invalide : erreur attendue ORA-02290 (CK_CLIENT_EMAIL)
BEGIN
    INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Test','Mail','12345678','pas-un-email');
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT ============================================================
PROMPT  2. RESERVATIONS
PROMPT ============================================================
PROMPT 2.1 Reservation valide (chambre 303, 3 nuits, acompte 100) + notification
BEGIN
    PKG_RESERVATION.ajouter('lhamdi', 3, '303', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+33, 100, :num);
END;
/
SELECT TYPE_NOTIF, NumReserv, DESTINATAIRE, MESSAGE FROM NOTIFICATION
WHERE NumReserv = (SELECT MAX(NumReserv) FROM RESERVATION WHERE NumChambre = '303' AND DATE_ARRIVEE = TRUNC(SYSDATE)+30);

PROMPT 2.2 Capacite depassee (2 personnes en chambre 101) : ORA-20005
BEGIN
    PKG_RESERVATION.ajouter('lhamdi', 3, '101', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+32, 50, :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.3 Chambre indisponible (memes dates que 2.1) : ORA-20006
BEGIN
    PKG_RESERVATION.ajouter('lhamdi', 4, '303', 2, TRUNC(SYSDATE)+31, TRUNC(SYSDATE)+32, 50, :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.4 Date d'arrivee passee : ORA-20003
BEGIN
    PKG_RESERVATION.ajouter('lhamdi', 3, '202', 2, TRUNC(SYSDATE)-1, TRUNC(SYSDATE)+1, 50, :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.5 Une femme de chambre ne peut pas reserver : ORA-20010
BEGIN
    PKG_RESERVATION.ajouter('sbenamor', 3, '202', 2, TRUNC(SYSDATE)+40, TRUNC(SYSDATE)+42, 50, :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.6 Modification des dates (nouvelle verification de disponibilite, nouveau total)
BEGIN
    PKG_RESERVATION.modifier(:num, 'lhamdi', p_depart => TRUNC(SYSDATE)+35);
END;
/
PROMPT 2.7 Un receptionniste ne peut pas annuler : ORA-20010
BEGIN
    PKG_RESERVATION.annuler(:num, 'nmejri');
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.8 Le chef annule (suppression logique)
BEGIN
    PKG_RESERVATION.annuler(:num, 'lhamdi');
END;
/
PROMPT 2.9 Historique des mouvements (trigger) : une MODIFICATION puis une ANNULATION
SELECT TYPE_MOUVEMENT, NumReserv, MONTANT_RESERV, DATE_DEB, DATE_FIN FROM MOUVEMENTS_RESERVATION
WHERE NumReserv = (SELECT MAX(NumReserv) FROM RESERVATION WHERE NumChambre = '303' AND DATE_ARRIVEE = TRUNC(SYSDATE)+30)
ORDER BY IdMouvement;
PROMPT 2.10 Transition de statut interdite ANNULEE -> CONFIRMEE : ORA-20041
BEGIN
    UPDATE RESERVATION SET STATUT = 'CONFIRMEE' WHERE NumReserv = :num;
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 2.11 Statut de la chambre 201 avant, apres reservation du jour, puis apres fin de sejour (trigger)
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';
BEGIN
    PKG_RESERVATION.ajouter('lhamdi', 2, '201', 1, TRUNC(SYSDATE), TRUNC(SYSDATE)+2, 50, :num2);
END;
/
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';
BEGIN
    PKG_RESERVATION.terminer(:num2, 'lhamdi');
END;
/
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';
PROMPT 2.12 Recherche par chambre
EXEC :rc := PKG_RESERVATION.chercher(p_numchambre => '303');
PRINT rc

PROMPT ============================================================
PROMPT  3. NETTOYAGE
PROMPT ============================================================
PROMPT 3.1 Affectation valide (chef, chambre 203, employee 9, demain matin)
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '203', 9, TRUNC(SYSDATE)+1, 'MATIN', :idn);
END;
/
PROMPT 3.2 Un receptionniste ne peut pas affecter : ORA-20010
BEGIN
    PKG_NETTOYAGE.ajouter('nmejri', '204', 9, TRUNC(SYSDATE)+1, 'MATIN', :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.3 Employe inactif : ORA-20021
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '204', 12, TRUNC(SYSDATE)+1, 'MATIN', :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.4 Maximum 5 chambres par demi-journee : 5 affectations OK puis la 6eme refusee (ORA-20022)
DECLARE
    v_id NUMBER;
BEGIN
    FOR r IN (SELECT NumChambre FROM CHAMBRE WHERE NumChambre IN ('101','102','103','104','105') ORDER BY 1) LOOP
        PKG_NETTOYAGE.ajouter('lhamdi', r.NumChambre, 10, TRUNC(SYSDATE)+1, 'MATIN', v_id);
    END LOOP;
    PKG_NETTOYAGE.ajouter('lhamdi', '201', 10, TRUNC(SYSDATE)+1, 'MATIN', v_id);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.5 Deuxieme nettoyage du meme jour sans raison : ORA-20023
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '203', 9, TRUNC(SYSDATE)+1, 'APRES_MIDI', :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.6 Le meme avec une observation : accepte
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '203', 9, TRUNC(SYSDATE)+1, 'APRES_MIDI', :junk, 'Renversement de boisson');
END;
/
PROMPT 3.7 Flux d'etats : PROGRAMMER vers TERMINER refuse (ORA-20024), puis ENCOURS, puis TERMINER
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '402', 7, TRUNC(SYSDATE), 'MATIN', :idn);
END;
/
BEGIN
    PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'TERMINER');
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
BEGIN
    PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'ENCOURS');
    PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'TERMINER');
END;
/
PROMPT 3.8 Une femme de chambre ne peut pas affecter : ORA-20010
BEGIN
    PKG_NETTOYAGE.ajouter('sbenamor', '204', 6, TRUNC(SYSDATE)+1, 'MATIN', :junk);
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.9 Annulation logique : la ligne reste, ANNULE = O
BEGIN
    PKG_NETTOYAGE.ajouter('lhamdi', '403', 7, TRUNC(SYSDATE), 'MATIN', :idn2);
    PKG_NETTOYAGE.annuler(:idn2, 'lhamdi');
END;
/
SELECT IdNettoyage, NumChambre, EtatNet, ANNULE FROM NETTOYAGE
WHERE ANNULE = 'O' AND NumChambre = '403' AND DATE_NETTOYAGE = TRUNC(SYSDATE);
PROMPT 3.10 Suppression physique interdite : ORA-20029
BEGIN
    DELETE FROM NETTOYAGE WHERE IdNettoyage = :idn2;
    DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 3.11 Recherche : nettoyages du jour (vue du chef), puis vue d'une femme de chambre
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'lhamdi', p_date_debut => TRUNC(SYSDATE), p_date_fin => TRUNC(SYSDATE));
PRINT rc
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'sbenamor');
PRINT rc
PROMPT 3.12 Nombre de nettoyages effectues depuis le 01/12
SELECT PKG_NETTOYAGE.nombre_nettoyages(NULL, DATE '2026-12-01', TRUNC(SYSDATE)) AS nb_termines FROM dual;
PROMPT 3.13 Generation du planning : chaque chambre nettoyee au moins une fois (apres-demain)
BEGIN
    PKG_NETTOYAGE.generer_planning('lhamdi', TRUNC(SYSDATE)+2, 'MATIN');
END;
/
SELECT COUNT(*) AS nettoyages, COUNT(DISTINCT NumChambre) AS chambres_couvertes
FROM NETTOYAGE WHERE DATE_NETTOYAGE = TRUNC(SYSDATE)+2 AND ANNULE = 'N';

PROMPT ============================================================
PROMPT  4. UTILISATEURS : authentification et recherche
PROMPT ============================================================
PROMPT 4.1 Authentification correcte
BEGIN
    DBMS_OUTPUT.PUT_LINE('Role : ' || PKG_UTILISATEUR.authentifier('nmejri', 'Hotel@2026'));
END;
/
PROMPT 4.2 Mauvais mot de passe : ORA-20035
BEGIN
    DBMS_OUTPUT.PUT_LINE('Role : ' || PKG_UTILISATEUR.authentifier('nmejri', 'mauvais123'));
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
PROMPT 4.3 Recherche des utilisateurs par role (le mot de passe n'est jamais retourne)
EXEC :rc := PKG_UTILISATEUR.chercher('sgharbi', p_role => 'FEMME DE CHAMBRE');
PRINT rc

PROMPT ============================================================
PROMPT  Annulation de toutes les donnees de test des sections 1 a 4
PROMPT ============================================================
ROLLBACK;

PROMPT ============================================================
PROMPT  5. UTILISATEURS : creation, modification, suppression (comptes Oracle reels)
PROMPT ============================================================
INSERT INTO EMPLOYE VALUES (SEQ_EMPLOYE.NEXTVAL,'Demo','Soutenance','99887766','demo.soutenance@hotelmarina.tn','Receptionniste',SYSDATE,1300,'ACTIF');
COMMIT;
BEGIN
    SELECT IdEmploye INTO :emp FROM EMPLOYE WHERE EmailEmp = 'demo.soutenance@hotelmarina.tn';
    PKG_UTILISATEUR.creer('sgharbi', :emp, 'demo_user', 'Demo2026x', 'RECEPTIONNISTE', :idu);
    PKG_UTILISATEUR.modifier('sgharbi', :idu, p_role => 'CHEF RECEPTIONNISTE');
    PKG_UTILISATEUR.supprimer('sgharbi', :idu);
END;
/
DELETE FROM EMPLOYE WHERE EmailEmp = 'demo.soutenance@hotelmarina.tn';
COMMIT;
PROMPT FIN DE LA DEMONSTRATION