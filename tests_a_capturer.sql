-- ===================================================================
-- TESTS A CAPTURER (un test = une capture, nommee avec son identifiant)
-- Executer les segments DANS L'ORDRE, chacun dans une feuille de la connexion indiquee.
-- Dans une feuille, executer le test voulu (selection + F5) puis capturer la sortie.
-- Les tests marques '(apres Nxx)' utilisent une variable creee par le test Nxx.
-- ===================================================================

-- CORRECTIF (hotel_conn) : 15 equipements minimum, a executer AVANT S02
-- INSERT INTO EQUIPEMENT VALUES (SEQ_EQUIPEMENT.NEXTVAL,'Fer a repasser');
-- INSERT INTO EQUIPEMENT VALUES (SEQ_EQUIPEMENT.NEXTVAL,'Telephone');
-- INSERT INTO EQUIPEMENT VALUES (SEQ_EQUIPEMENT.NEXTVAL,'Bouilloire');
-- INSERT INTO EQUIPEMENT VALUES (SEQ_EQUIPEMENT.NEXTVAL,'Peignoir');
-- INSERT INTO EQUIPEMENT VALUES (SEQ_EQUIPEMENT.NEXTVAL,'Lit bebe');
-- COMMIT;

-- ******************************************************************
-- SEGMENT 1 : CONNEXION HOTEL_CONN
-- ******************************************************************
SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR idn3 NUMBER
VAR idn4 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT 
PROMPT ===== S01 : Liste des tables du schema =====
-- Attendu : Les 13 tables du schema, de AUDIT_CONNEXION a UTILISATEUR.
-- Capture a enregistrer sous : captures/S01.png
SELECT table_name FROM user_tables ORDER BY table_name;

PROMPT 
PROMPT ===== S02 : Nombre de lignes par table =====
-- Attendu : Au moins 15 lignes par table (EMPLOYE comprise). Les deux tables d'audit sont alimentees automatiquement par les triggers.
-- Capture a enregistrer sous : captures/S02.png
SELECT 'EMPLOYE' t, COUNT(*) n FROM EMPLOYE UNION ALL
SELECT 'UTILISATEUR', COUNT(*) FROM UTILISATEUR UNION ALL
SELECT 'HORAIRE_TRAVAIL', COUNT(*) FROM HORAIRE_TRAVAIL UNION ALL
SELECT 'CLIENT', COUNT(*) FROM CLIENT UNION ALL
SELECT 'CHAMBRE', COUNT(*) FROM CHAMBRE UNION ALL
SELECT 'EQUIPEMENT', COUNT(*) FROM EQUIPEMENT UNION ALL
SELECT 'CHAMBRE_EQUIPEMENT', COUNT(*) FROM CHAMBRE_EQUIPEMENT UNION ALL
SELECT 'RESERVATION', COUNT(*) FROM RESERVATION UNION ALL
SELECT 'MOUVEMENTS_RESERVATION', COUNT(*) FROM MOUVEMENTS_RESERVATION UNION ALL
SELECT 'NETTOYAGE', COUNT(*) FROM NETTOYAGE UNION ALL
SELECT 'NOTIFICATION', COUNT(*) FROM NOTIFICATION UNION ALL
SELECT 'AUDIT_LDD', COUNT(*) FROM AUDIT_LDD UNION ALL
SELECT 'AUDIT_CONNEXION', COUNT(*) FROM AUDIT_CONNEXION;

PROMPT 
PROMPT ===== S03 : Sequences et index =====
-- Attendu : 7 sequences metier SEQ_*, plus les sequences d'audit, et les index IDX_* crees pour le projet.
-- Capture a enregistrer sous : captures/S03.png
SELECT sequence_name FROM user_sequences ORDER BY 1;
SELECT index_name, table_name FROM user_indexes WHERE index_name LIKE 'IDX%' ORDER BY table_name, index_name;

PROMPT 
PROMPT ===== S04 : Contraintes par table =====
-- Attendu : Pour chaque table, le nombre de cles primaires (P), cles etrangeres (R), contraintes UNIQUE (U) et CHECK ou NOT NULL (C).
-- Capture a enregistrer sous : captures/S04.png
SELECT table_name, constraint_type, COUNT(*) AS nb
FROM user_constraints
WHERE table_name IN ('EMPLOYE','CLIENT','CHAMBRE','RESERVATION','NETTOYAGE','UTILISATEUR')
GROUP BY table_name, constraint_type
ORDER BY table_name, constraint_type;

PROMPT 
PROMPT ===== S05 : Chambres, position par rapport a la mer et equipements =====
-- Attendu : 20 chambres avec capacite, position (FACE_MER, COTE_MER, SANS_VUE) et liste des equipements.
-- Capture a enregistrer sous : captures/S05.png
SELECT NumChambre, TypeChambre, CAPACITE, POSITION_MER, EQUIPEMENTS FROM V_CHAMBRE_INFO ORDER BY NumChambre;

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== G01 : Message d'information =====
-- Attendu : Affichage de : Reservation ajoutee avec succes. (No 99).
-- Capture a enregistrer sous : captures/G01.png
BEGIN
  PKG_MESSAGES.info(PKG_MESSAGES.INF_RESERV_AJOUTEE, 'No 99');
END;
/

PROMPT 
PROMPT ===== G02 : Message d'erreur =====
-- Attendu : ORA-20005 : le nombre de personnes depasse la capacite de la chambre.
-- Capture a enregistrer sous : captures/G02.png
BEGIN
  PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CAPACITE_DEPASSEE, 'chambre 101');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== C01 : Client en double (meme nom et prenom, casse differente) =====
-- Attendu : ORA-20040 : ce client existe deja (trigger TRG_CLIENT_DOUBLON).
-- Capture a enregistrer sous : captures/C01.png
BEGIN
  INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','ben salah','AHMED',NULL,NULL);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== C02 : Email invalide =====
-- Attendu : ORA-02290 : contrainte CK_CLIENT_EMAIL violee.
-- Capture a enregistrer sous : captures/C02.png
BEGIN
  INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Test','Mail','12345678','pas-un-email');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== C03 : Telephone invalide =====
-- Attendu : ORA-02290 : contrainte CK_CLIENT_TEL violee.
-- Capture a enregistrer sous : captures/C03.png
BEGIN
  INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Test','Tel','123','tel.test@mail.tn');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== C04 : Prenom obligatoire pour une personne physique =====
-- Attendu : ORA-02290 : contrainte CK_CLIENT_PRENOM violee.
-- Capture a enregistrer sous : captures/C04.png
BEGIN
  INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Sansprenom',NULL,'55443322','sp@mail.tn');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== C05 : Email deja utilise par un autre client =====
-- Attendu : ORA-00001 : contrainte UQ_CLIENT_EMAIL violee.
-- Capture a enregistrer sous : captures/C05.png
BEGIN
  INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Autre','Personne','55001122','ahmed.bensalah@gmail.com');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== C06 : Insertions valides : personne physique et personne morale =====
-- Attendu : Deux lignes inserees ; la personne morale n'a pas de prenom.
-- Capture a enregistrer sous : captures/C06.png
INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'PHYSIQUE','Gharsallah','Nour','96001122','nour.g@gmail.com');
INSERT INTO CLIENT VALUES (SEQ_CLIENT.NEXTVAL,'MORALE','Hotel Partners SARL',NULL,'71001122','contact@hotelpartners.tn');
SELECT IdClt, TypeClt, NomClt, PrenomClt FROM CLIENT WHERE IdClt >= (SELECT MAX(IdClt) - 1 FROM CLIENT);

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== R01 : Reservation valide et notification de confirmation =====
-- Attendu : Reservation ajoutee (3 nuits a 165 TND, total 495), statut CONFIRMEE, une notification CONFIRMATION enregistree.
-- Capture a enregistrer sous : captures/R01.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '303', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+33, 100, :num);
END;
/
SELECT NumReserv, NumChambre, DATE_ARRIVEE, DATE_DEPART, STATUT, MONTANT_TOTAL, MONTANT_RESERV FROM RESERVATION WHERE NumReserv = :num;
SELECT TYPE_NOTIF, DESTINATAIRE, MESSAGE FROM NOTIFICATION WHERE NumReserv = :num;

PROMPT 
PROMPT ===== R02 : Capacite de la chambre depassee =====
-- Attendu : ORA-20005 : 2 personnes dans une chambre de capacite 1.
-- Capture a enregistrer sous : captures/R02.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '101', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+32, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R03 : Chambre indisponible (chevauchement) =====
-- Attendu : ORA-20006 : la chambre 103 est deja reservee du 10 au 14 decembre.
-- Capture a enregistrer sous : captures/R03.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '103', 2, DATE '2026-12-12', DATE '2026-12-13', 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R04 : Date d'arrivee dans le passe =====
-- Attendu : ORA-20003.
-- Capture a enregistrer sous : captures/R04.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '202', 2, TRUNC(SYSDATE)-1, TRUNC(SYSDATE)+1, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R05 : Une femme de chambre ne peut pas reserver =====
-- Attendu : ORA-20010 : droit insuffisant.
-- Capture a enregistrer sous : captures/R05.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('sbenamor', 3, '202', 2, TRUNC(SYSDATE)+40, TRUNC(SYSDATE)+42, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R06 : Acompte superieur au total =====
-- Attendu : ORA-20007 : acompte invalide (total 110).
-- Capture a enregistrer sous : captures/R06.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '101', 1, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+31, 500, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R07 : Client inexistant =====
-- Attendu : ORA-20002.
-- Capture a enregistrer sous : captures/R07.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 999, '101', 1, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+31, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R08 : Chambre en maintenance =====
-- Attendu : ORA-20011 : la chambre 105 est en maintenance.
-- Capture a enregistrer sous : captures/R08.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '105', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+31, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R09 : Chambre inexistante =====
-- Attendu : ORA-20001.
-- Capture a enregistrer sous : captures/R09.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '999', 2, TRUNC(SYSDATE)+30, TRUNC(SYSDATE)+31, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R10 : Modification des dates : nouveau total =====
-- Attendu : Reservation de 2 nuits (total 380) prolongee a 5 nuits (nouveau total 950).
-- Capture a enregistrer sous : captures/R10.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 4, '302', 2, TRUNC(SYSDATE)+50, TRUNC(SYSDATE)+52, 100, :num);
  PKG_RESERVATION.modifier(:num, 'lhamdi', p_depart => TRUNC(SYSDATE)+55);
END;
/
SELECT NumReserv, NumChambre, DATE_ARRIVEE, DATE_DEPART, MONTANT_TOTAL FROM RESERVATION WHERE NumReserv = :num;

PROMPT 
PROMPT ===== R11 : Modification des dates : nouvelle verification de disponibilite =====
-- Attendu : ORA-20006 : les nouvelles dates chevauchent la reservation du 10 au 14 decembre.
-- Capture a enregistrer sous : captures/R11.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '103', 2, DATE '2026-12-20', DATE '2026-12-22', 100, v);
  PKG_RESERVATION.modifier(v, 'lhamdi', p_arrivee => DATE '2026-12-12', p_depart => DATE '2026-12-13');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R12 : Modification : capacite depassee =====
-- Attendu : ORA-20005 : 9 personnes dans la chambre 103 (capacite 2).
-- Capture a enregistrer sous : captures/R12.png
BEGIN
  PKG_RESERVATION.modifier(15, 'lhamdi', p_nbr_personnes => 9);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R13 : Un receptionniste ne peut pas annuler =====
-- Attendu : ORA-20010 : seul le chef peut annuler.
-- Capture a enregistrer sous : captures/R13.png
BEGIN
  PKG_RESERVATION.annuler(15, 'nmejri');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R14 : Annulation par le chef et historique des mouvements =====
-- Attendu : Statut ANNULEE (suppression logique) ; l'historique contient une MODIFICATION puis une ANNULATION avec les anciennes dates.
-- Capture a enregistrer sous : captures/R14.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 5, '304', 3, TRUNC(SYSDATE)+60, TRUNC(SYSDATE)+63, 200, :num);
  PKG_RESERVATION.modifier(:num, 'lhamdi', p_depart => TRUNC(SYSDATE)+65);
  PKG_RESERVATION.annuler(:num, 'lhamdi');
END;
/
SELECT NumReserv, STATUT FROM RESERVATION WHERE NumReserv = :num;
SELECT TYPE_MOUVEMENT, NumReserv, MONTANT_RESERV, DATE_DEB, DATE_FIN FROM MOUVEMENTS_RESERVATION WHERE NumReserv = :num ORDER BY IdMouvement;

PROMPT 
PROMPT ===== R15 : Transition de statut interdite =====
-- Attendu : ORA-20041 : ANNULEE vers CONFIRMEE refuse par le trigger TRG_RESERV_STATUT_FLOW.
-- Capture a enregistrer sous : captures/R15.png
BEGIN
  UPDATE RESERVATION SET STATUT = 'CONFIRMEE' WHERE NumReserv = 9;
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R16 : Annulation impossible le jour d'arrivee =====
-- Attendu : ORA-20009 : annulation refusee car le sejour commence aujourd'hui.
-- Capture a enregistrer sous : captures/R16.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '104', 2, TRUNC(SYSDATE), TRUNC(SYSDATE)+1, 50, v);
  PKG_RESERVATION.annuler(v, 'lhamdi');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== R17 : Statut de la chambre mis a jour par trigger =====
-- Attendu : Chambre 201 : DISPONIBLE avant, OCCUPEE apres la reservation du jour, DISPONIBLE apres la fin du sejour.
-- Capture a enregistrer sous : captures/R17.png
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 2, '201', 1, TRUNC(SYSDATE), TRUNC(SYSDATE)+2, 50, :num);
END;
/
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';
BEGIN
  PKG_RESERVATION.terminer(:num, 'lhamdi');
END;
/
SELECT NumChambre, STATUT FROM CHAMBRE WHERE NumChambre = '201';

PROMPT 
PROMPT ===== R18 : Recherche par client, par chambre et par dates =====
-- Attendu : Trois listes : reservations du client 1, de la chambre 103, puis celles arrivant entre le 20 et le 31 decembre.
-- Capture a enregistrer sous : captures/R18.png
EXEC :rc := PKG_RESERVATION.chercher(p_idclt => 1);
PRINT rc
EXEC :rc := PKG_RESERVATION.chercher(p_numchambre => '103');
PRINT rc
EXEC :rc := PKG_RESERVATION.chercher(p_date_debut => DATE '2026-12-20', p_date_fin => DATE '2026-12-31');
PRINT rc

PROMPT 
PROMPT ===== R19 : Annulation automatique d'une reservation non payee =====
-- Attendu : Reservation avec acompte 0 arrivant aujourd'hui : passe a ANNULEE apres annuler_non_payees.
-- Capture a enregistrer sous : captures/R19.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '304', 2, TRUNC(SYSDATE), TRUNC(SYSDATE)+1, 0, :num);
  PKG_RESERVATION.annuler_non_payees;
END;
/
SELECT NumReserv, NumChambre, MONTANT_RESERV, STATUT FROM RESERVATION WHERE NumReserv = :num;

PROMPT 
PROMPT ===== R20 : Rappel avant l'arrivee (sans doublon) =====
-- Attendu : Une confirmation et un seul rappel ; le deuxieme appel de envoyer_rappels n'en cree pas d'autre.
-- Capture a enregistrer sous : captures/R20.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 4, '302', 2, TRUNC(SYSDATE)+1, TRUNC(SYSDATE)+3, 50, :num);
  PKG_RESERVATION.envoyer_rappels;
  PKG_RESERVATION.envoyer_rappels;
END;
/
SELECT TYPE_NOTIF, NumReserv, MESSAGE FROM NOTIFICATION WHERE NumReserv = :num ORDER BY IdNotif;

PROMPT 
PROMPT ===== R21 : Synchronisation quotidienne du statut des chambres =====
-- Attendu : Seules les chambres avec un sejour confirme en cours sont OCCUPEE ; la chambre 105 reste en MAINTENANCE.
-- Capture a enregistrer sous : captures/R21.png
EXEC MAJ_STATUT_CHAMBRES;
SELECT NumChambre, STATUT FROM CHAMBRE WHERE STATUT <> 'DISPONIBLE' ORDER BY 1;

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== N01 : Affectation valide par le chef =====
-- Attendu : Nettoyage cree a l'etat PROGRAMMER, non annule.
-- Capture a enregistrer sous : captures/N01.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '203', 9, TRUNC(SYSDATE)+1, 'MATIN', :idn);
END;
/
SELECT IdNettoyage, NumChambre, IdEmploye, DATE_NETTOYAGE, DEMI_JOURNEE, EtatNet, ANNULE FROM NETTOYAGE WHERE IdNettoyage = :idn;

PROMPT 
PROMPT ===== N02 : Un receptionniste ne peut pas affecter =====
-- Attendu : ORA-20010.
-- Capture a enregistrer sous : captures/N02.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('nmejri', '204', 9, TRUNC(SYSDATE)+1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N03 : Employee inactive =====
-- Attendu : ORA-20021.
-- Capture a enregistrer sous : captures/N03.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '204', 12, TRUNC(SYSDATE)+1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N04 : Employe qui n'est pas femme de chambre =====
-- Attendu : ORA-20021 (l'employe 1 est administrateur).
-- Capture a enregistrer sous : captures/N04.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '204', 1, TRUNC(SYSDATE)+1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N05 : Date de nettoyage dans le passe =====
-- Attendu : ORA-20027.
-- Capture a enregistrer sous : captures/N05.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '204', 9, TRUNC(SYSDATE)-1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N06 : Demi-journee invalide =====
-- Attendu : ORA-20050.
-- Capture a enregistrer sous : captures/N06.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '204', 9, TRUNC(SYSDATE)+1, 'SOIR', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N07 : Chambre inexistante =====
-- Attendu : ORA-20001.
-- Capture a enregistrer sous : captures/N07.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '999', 9, TRUNC(SYSDATE)+1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N08 : Maximum 5 chambres par employee et par demi-journee =====
-- Attendu : Cinq affectations acceptees, la sixieme est refusee : ORA-20022 (trigger TRG_NETTOYAGE_REGLES).
-- Capture a enregistrer sous : captures/N08.png
DECLARE
  v NUMBER;
BEGIN
  FOR r IN (SELECT NumChambre FROM CHAMBRE WHERE NumChambre IN ('101','102','103','104','105') ORDER BY 1) LOOP
    PKG_NETTOYAGE.ajouter('lhamdi', r.NumChambre, 10, TRUNC(SYSDATE)+3, 'MATIN', v);
  END LOOP;
  PKG_NETTOYAGE.ajouter('lhamdi', '201', 10, TRUNC(SYSDATE)+3, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N09 : Deuxieme nettoyage le meme jour sans observation =====
-- Attendu : ORA-20023 : une observation est obligatoire.
-- Capture a enregistrer sous : captures/N09.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '205', 8, TRUNC(SYSDATE)+8, 'MATIN', v);
  PKG_NETTOYAGE.ajouter('lhamdi', '205', 8, TRUNC(SYSDATE)+8, 'APRES_MIDI', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N10 : Deuxieme nettoyage le meme jour avec observation =====
-- Attendu : Les deux nettoyages sont acceptes ; le second porte la raison.
-- Capture a enregistrer sous : captures/N10.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '205', 8, TRUNC(SYSDATE)+9, 'MATIN', :idn2);
  PKG_NETTOYAGE.ajouter('lhamdi', '205', 8, TRUNC(SYSDATE)+9, 'APRES_MIDI', :idn3, 'Renversement de boisson');
END;
/
SELECT IdNettoyage, NumChambre, DEMI_JOURNEE, OBSERVATION FROM NETTOYAGE WHERE IdNettoyage IN (:idn2, :idn3) ORDER BY 1;

PROMPT 
PROMPT ===== N11 : Flux d'etats : PROGRAMMER vers TERMINER refuse =====
-- Attendu : ORA-20024 : il faut passer par ENCOURS.
-- Capture a enregistrer sous : captures/N11.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '401', 11, TRUNC(SYSDATE), 'MATIN', :idn);
  PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'TERMINER');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N12 : Flux d'etats : ENCOURS puis TERMINER (apres N11) =====
-- Attendu : Le nettoyage de N11 passe a ENCOURS puis a TERMINER.
-- Capture a enregistrer sous : captures/N12.png
BEGIN
  PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'ENCOURS');
  PKG_NETTOYAGE.modifier(:idn, 'lhamdi', p_etat => 'TERMINER');
END;
/
SELECT IdNettoyage, NumChambre, EtatNet FROM NETTOYAGE WHERE IdNettoyage = :idn;

PROMPT 
PROMPT ===== N13 : Modification refusee un autre jour que le nettoyage =====
-- Attendu : ORA-20025 : le nettoyage 14 date du 2 decembre.
-- Capture a enregistrer sous : captures/N13.png
BEGIN
  PKG_NETTOYAGE.modifier(14, 'lhamdi', p_observation => 'test');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N14 : Nombre de nettoyages superieur a 1 sans observation =====
-- Attendu : ORA-20023.
-- Capture a enregistrer sous : captures/N14.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '402', 11, TRUNC(SYSDATE), 'MATIN', :idn2);
  PKG_NETTOYAGE.modifier(:idn2, 'lhamdi', p_nombre => 2);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N15 : Nombre de nettoyages modifie avec observation (apres N14) =====
-- Attendu : Modification acceptee : nombre 2 et observation enregistree.
-- Capture a enregistrer sous : captures/N15.png
BEGIN
  PKG_NETTOYAGE.modifier(:idn2, 'lhamdi', p_nombre => 2, p_observation => 'Deuxieme passage a la demande du client');
END;
/
SELECT IdNettoyage, NOMBRE_NETTOYAGES, OBSERVATION FROM NETTOYAGE WHERE IdNettoyage = :idn2;

PROMPT 
PROMPT ===== N16 : La femme de chambre change l'etat de son nettoyage =====
-- Attendu : Son nettoyage du jour passe a ENCOURS.
-- Capture a enregistrer sous : captures/N16.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '403', 6, TRUNC(SYSDATE), 'MATIN', :idn3);
  PKG_NETTOYAGE.modifier(:idn3, 'sbenamor', p_etat => 'ENCOURS');
END;
/
SELECT IdNettoyage, NumChambre, IdEmploye, EtatNet FROM NETTOYAGE WHERE IdNettoyage = :idn3;

PROMPT 
PROMPT ===== N17 : Elle ne peut pas modifier le nettoyage d'une collegue (apres N11) =====
-- Attendu : ORA-20010.
-- Capture a enregistrer sous : captures/N17.png
BEGIN
  PKG_NETTOYAGE.modifier(:idn, 'sbenamor', p_etat => 'ENCOURS');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N18 : Elle ne peut modifier que l'etat (apres N16) =====
-- Attendu : ORA-20010 : changement du nombre refuse.
-- Capture a enregistrer sous : captures/N18.png
BEGIN
  PKG_NETTOYAGE.modifier(:idn3, 'sbenamor', p_nombre => 3);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N19 : Annulation logique =====
-- Attendu : La ligne reste dans la table avec ANNULE = O.
-- Capture a enregistrer sous : captures/N19.png
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '404', 7, TRUNC(SYSDATE), 'MATIN', :idn4);
  PKG_NETTOYAGE.annuler(:idn4, 'lhamdi');
END;
/
SELECT IdNettoyage, NumChambre, EtatNet, ANNULE FROM NETTOYAGE WHERE IdNettoyage = :idn4;

PROMPT 
PROMPT ===== N20 : Annulation d'un nettoyage deja annule (apres N19) =====
-- Attendu : ORA-20026.
-- Capture a enregistrer sous : captures/N20.png
BEGIN
  PKG_NETTOYAGE.annuler(:idn4, 'lhamdi');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N21 : Annulation d'un nettoyage termine =====
-- Attendu : ORA-20024 : nettoyage deja termine.
-- Capture a enregistrer sous : captures/N21.png
BEGIN
  PKG_NETTOYAGE.annuler(14, 'lhamdi');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N22 : Suppression physique interdite =====
-- Attendu : ORA-20029 (trigger TRG_NETTOYAGE_NO_DELETE).
-- Capture a enregistrer sous : captures/N22.png
BEGIN
  DELETE FROM NETTOYAGE WHERE IdNettoyage = 1;
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N23 : Modification d'une colonne non modifiable =====
-- Attendu : ORA-20028 (trigger TRG_NETTOYAGE_MODIF).
-- Capture a enregistrer sous : captures/N23.png
BEGIN
  UPDATE NETTOYAGE SET DEMI_JOURNEE = 'APRES_MIDI' WHERE IdNettoyage = 1;
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== N24 : Recherche par date, par chambre, par employee, et vue de la femme de chambre =====
-- Attendu : Quatre listes ; la derniere ne contient que les nettoyages de sbenamor.
-- Capture a enregistrer sous : captures/N24.png
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'lhamdi', p_date_debut => TRUNC(SYSDATE), p_date_fin => TRUNC(SYSDATE));
PRINT rc
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'lhamdi', p_numchambre => '101');
PRINT rc
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'lhamdi', p_idemploye => 6);
PRINT rc
EXEC :rc := PKG_NETTOYAGE.chercher(p_login => 'sbenamor');
PRINT rc

PROMPT 
PROMPT ===== N25 : Nombre de nettoyages effectues =====
-- Attendu : Total depuis le 1er decembre, et total pour la chambre 101.
-- Capture a enregistrer sous : captures/N25.png
SELECT PKG_NETTOYAGE.nombre_nettoyages(NULL, DATE '2026-12-01', TRUNC(SYSDATE)) AS total, PKG_NETTOYAGE.nombre_nettoyages('101') AS chambre_101 FROM dual;

PROMPT 
PROMPT ===== N26 : Generation du planning : chaque chambre nettoyee au moins une fois =====
-- Attendu : 20 nettoyages planifies pour 20 chambres couvertes.
-- Capture a enregistrer sous : captures/N26.png
BEGIN
  PKG_NETTOYAGE.generer_planning('lhamdi', TRUNC(SYSDATE)+2, 'MATIN');
END;
/
SELECT COUNT(*) AS nettoyages, COUNT(DISTINCT NumChambre) AS chambres_couvertes FROM NETTOYAGE WHERE DATE_NETTOYAGE = TRUNC(SYSDATE)+2 AND ANNULE = 'N';

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== U00 : Preparation : un employe de test sans compte =====
-- (preparation, pas de capture)
BEGIN
  INSERT INTO EMPLOYE VALUES (SEQ_EMPLOYE.NEXTVAL,'Demo','Soutenance','99887766','demo.soutenance@hotelmarina.tn','Receptionniste',SYSDATE,1300,'ACTIF');
  COMMIT;
  SELECT IdEmploye INTO :emp FROM EMPLOYE WHERE EmailEmp = 'demo.soutenance@hotelmarina.tn';
END;
/

PROMPT 
PROMPT ===== U01 : Comptes Oracle reels des utilisateurs de l'application =====
-- Attendu : 15 comptes Oracle (un par utilisateur applicatif).
-- Capture a enregistrer sous : captures/U01.png
SELECT COUNT(*) AS comptes_oracle FROM ALL_USERS WHERE USERNAME IN (SELECT UPPER(Login) FROM UTILISATEUR);

PROMPT 
PROMPT ===== U02 : Creation refusee a un non-administrateur =====
-- Attendu : ORA-20010.
-- Capture a enregistrer sous : captures/U02.png
BEGIN
  PKG_UTILISATEUR.creer('nmejri', :emp, 'tcompte', 'Test2026x', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U03 : Login invalide =====
-- Attendu : ORA-20034.
-- Capture a enregistrer sous : captures/U03.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', :emp, 'Compte-1', 'Test2026x', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U04 : Mot de passe trop faible =====
-- Attendu : ORA-20033.
-- Capture a enregistrer sous : captures/U04.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', :emp, 'tcompte', 'abc', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U05 : Login deja utilise =====
-- Attendu : ORA-20030.
-- Capture a enregistrer sous : captures/U05.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', :emp, 'nmejri', 'Test2026x', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U06 : Employe possedant deja un compte =====
-- Attendu : ORA-20036.
-- Capture a enregistrer sous : captures/U06.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', 1, 'nouveau', 'Test2026x', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U07 : Role invalide =====
-- Attendu : ORA-20032.
-- Capture a enregistrer sous : captures/U07.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', :emp, 'tcompte', 'Test2026x', 'PIRATE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U08 : Employe inexistant =====
-- Attendu : ORA-20037.
-- Capture a enregistrer sous : captures/U08.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', 999, 'tcompte', 'Test2026x', 'RECEPTIONNISTE', :idu);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U09 : Creation d'un utilisateur et de son compte Oracle =====
-- Attendu : Utilisateur cree ; la colonne compte_oracle vaut 1.
-- Capture a enregistrer sous : captures/U09.png
BEGIN
  PKG_UTILISATEUR.creer('sgharbi', :emp, 'tcompte', 'Test2026x', 'RECEPTIONNISTE', :idu);
END;
/
SELECT u.Login, u.Role, (SELECT COUNT(*) FROM ALL_USERS a WHERE a.USERNAME = UPPER(u.Login)) AS compte_oracle FROM UTILISATEUR u WHERE u.IdUtilisateur = :idu;

PROMPT 
PROMPT ===== U10 : Modification du role et du mot de passe =====
-- Attendu : Le role devient CHEF RECEPTIONNISTE ; le role Oracle est change en meme temps.
-- Capture a enregistrer sous : captures/U10.png
BEGIN
  PKG_UTILISATEUR.modifier('sgharbi', :idu, p_role => 'CHEF RECEPTIONNISTE', p_mdp => 'Nouveau2026');
END;
/
SELECT Login, Role FROM UTILISATEUR WHERE IdUtilisateur = :idu;

PROMPT 
PROMPT ===== U11 : Authentification correcte =====
-- Attendu : Role : CHEF RECEPTIONNISTE.
-- Capture a enregistrer sous : captures/U11.png
BEGIN
  DBMS_OUTPUT.PUT_LINE('Role : ' || PKG_UTILISATEUR.authentifier('tcompte', 'Nouveau2026'));
END;
/

PROMPT 
PROMPT ===== U12 : Authentification avec l'ancien mot de passe =====
-- Attendu : ORA-20035 : login ou mot de passe incorrect.
-- Capture a enregistrer sous : captures/U12.png
BEGIN
  DBMS_OUTPUT.PUT_LINE('Role : ' || PKG_UTILISATEUR.authentifier('tcompte', 'Test2026x'));
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U13 : Recherche par role et par login =====
-- Attendu : Les femmes de chambre (9 lignes), puis le compte tcompte ; le mot de passe n'est jamais affiche.
-- Capture a enregistrer sous : captures/U13.png
EXEC :rc := PKG_UTILISATEUR.chercher('sgharbi', p_role => 'FEMME DE CHAMBRE');
PRINT rc
EXEC :rc := PKG_UTILISATEUR.chercher('sgharbi', p_login => 'tcompte');
PRINT rc

PROMPT 
PROMPT ===== U14 : Un administrateur ne peut pas supprimer son propre compte =====
-- Attendu : ORA-20038.
-- Capture a enregistrer sous : captures/U14.png
BEGIN
  PKG_UTILISATEUR.supprimer('sgharbi', 1);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== U15 : Suppression de l'utilisateur et de son compte Oracle =====
-- Attendu : Utilisateur supprime ; plus aucune ligne pour tcompte.
-- Capture a enregistrer sous : captures/U15.png
BEGIN
  PKG_UTILISATEUR.supprimer('sgharbi', :idu);
END;
/
SELECT COUNT(*) AS lignes_tcompte FROM UTILISATEUR WHERE Login = 'tcompte';

PROMPT 
PROMPT ===== U16 : Nettoyage : suppression de l'employe de test =====
-- (preparation, pas de capture)
DELETE FROM EMPLOYE WHERE EmailEmp = 'demo.soutenance@hotelmarina.tn';
COMMIT;

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== P00 : Preparation : horaires elargis pour nmejri =====
-- (preparation, pas de capture)
UPDATE HORAIRE_TRAVAIL SET HEURE_DEBUT = 0, HEURE_FIN = 24 WHERE IdEmploye = 3;
COMMIT;

ROLLBACK;

-- ******************************************************************
-- SEGMENT 2 : CONNEXION RECEPT_NMEJRI
-- ******************************************************************
ALTER SESSION SET CURRENT_SCHEMA = HOTEL;
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT 
PROMPT ===== P01 : Roles de la session du receptionniste =====
-- Attendu : Utilisateur NMEJRI, roles CONNECT et R_HOTEL_RECEPT.
-- Capture a enregistrer sous : captures/P01.png
SELECT USER FROM dual;
SELECT * FROM SESSION_ROLES;

PROMPT 
PROMPT ===== P02 : Aucun acces direct aux tables =====
-- Attendu : Trois erreurs ORA-00942 : table ou vue inexistante.
-- Capture a enregistrer sous : captures/P02.png
SELECT COUNT(*) FROM RESERVATION;
DELETE FROM CLIENT;
SELECT * FROM EMPLOYE;

PROMPT 
PROMPT ===== P03 : Les vues autorisees fonctionnent =====
-- Attendu : Chambres et equipements, employes sans salaire, reservations non annulees.
-- Capture a enregistrer sous : captures/P03.png
SELECT NumChambre, TypeChambre, CAPACITE, EQUIPEMENTS FROM V_CHAMBRE_INFO WHERE NumChambre IN ('103','301');
SELECT * FROM V_EMPLOYE_PUBLIC;
SELECT COUNT(*) AS reservations_visibles FROM V_RESERVATION_RECEPT;

PROMPT 
PROMPT ===== P04 : Le salaire est masque =====
-- Attendu : ORA-00904 : la colonne SALAIRE n'existe pas dans la vue.
-- Capture a enregistrer sous : captures/P04.png
SELECT SALAIRE FROM V_EMPLOYE_PUBLIC;

PROMPT 
PROMPT ===== P05 : Le receptionniste reserve sous son propre login =====
-- Attendu : Reservation ajoutee avec succes.
-- Capture a enregistrer sous : captures/P05.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('nmejri', 3, '203', 2, TRUNC(SYSDATE)+10, TRUNC(SYSDATE)+12, 50, v);
END;
/

PROMPT 
PROMPT ===== P06 : Il ne peut pas agir sous le login d'un autre =====
-- Attendu : ORA-20010 : identite non conforme.
-- Capture a enregistrer sous : captures/P06.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 3, '203', 2, TRUNC(SYSDATE)+20, TRUNC(SYSDATE)+22, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== P07 : Il ne peut pas annuler une reservation =====
-- Attendu : ORA-20010.
-- Capture a enregistrer sous : captures/P07.png
BEGIN
  PKG_RESERVATION.annuler(15, 'nmejri');
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== P08 : Il n'a pas acces au package des utilisateurs =====
-- Attendu : PLS-00201 : l'identifiant PKG_UTILISATEUR doit etre declare.
-- Capture a enregistrer sous : captures/P08.png
BEGIN
  PKG_UTILISATEUR.supprimer('nmejri', 5);
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 3 : CONNEXION HOTEL_CONN
-- ******************************************************************
SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR idn3 NUMBER
VAR idn4 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT 
PROMPT ===== P09 : Preparation : nmejri hors de ses heures de travail =====
-- (preparation, pas de capture)
UPDATE HORAIRE_TRAVAIL
SET HEURE_DEBUT = CASE WHEN TO_NUMBER(TO_CHAR(SYSDATE,'HH24')) >= 12 THEN 0  ELSE 12 END,
    HEURE_FIN   = CASE WHEN TO_NUMBER(TO_CHAR(SYSDATE,'HH24')) >= 12 THEN 12 ELSE 24 END
WHERE IdEmploye = 3;
COMMIT;

ROLLBACK;

-- ******************************************************************
-- SEGMENT 4 : CONNEXION RECEPT_NMEJRI
-- ******************************************************************
ALTER SESSION SET CURRENT_SCHEMA = HOTEL;
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT 
PROMPT ===== P10 : Operations refusees hors des heures de travail =====
-- Attendu : ORA-20051 pour la reservation et pour la recherche ; 0 ligne visible dans la vue.
-- Capture a enregistrer sous : captures/P10.png
DECLARE
  v NUMBER;
BEGIN
  PKG_RESERVATION.ajouter('nmejri', 3, '203', 2, TRUNC(SYSDATE)+10, TRUNC(SYSDATE)+12, 50, v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/
SELECT COUNT(*) AS reservations_visibles FROM V_RESERVATION_RECEPT;
DECLARE
  c SYS_REFCURSOR;
BEGIN
  c := PKG_RESERVATION.chercher(p_idclt => 1);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 5 : CONNEXION HOTEL_CONN
-- ******************************************************************
SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR idn3 NUMBER
VAR idn4 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT 
PROMPT ===== P11 : Preparation : horaires restaures et reservation non payee du jour =====
-- (preparation, pas de capture)
UPDATE HORAIRE_TRAVAIL SET HEURE_DEBUT = 7, HEURE_FIN = 15 WHERE IdEmploye = 3;
INSERT INTO RESERVATION VALUES (SEQ_RESERVATION.NEXTVAL, 2, '202', 2, TRUNC(SYSDATE), TRUNC(SYSDATE)+1, SYSDATE, 'CONFIRMEE', 220, 0);
COMMIT;

ROLLBACK;

-- ******************************************************************
-- SEGMENT 6 : CONNEXION RECEPT_NMEJRI
-- ******************************************************************
ALTER SESSION SET CURRENT_SCHEMA = HOTEL;
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT 
PROMPT ===== P12 : Le trigger bloque l'annulation par un receptionniste =====
-- Attendu : ORA-20052 : seul le chef peut annuler (meme via le traitement automatique).
-- Capture a enregistrer sous : captures/P12.png
BEGIN
  PKG_RESERVATION.annuler_non_payees;
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 7 : CONNEXION CHEF_LHAMDI
-- ******************************************************************
ALTER SESSION SET CURRENT_SCHEMA = HOTEL;
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT 
PROMPT ===== P13 : Le chef lance l'annulation automatique =====
-- Attendu : La reservation non payee du jour passe a ANNULEE.
-- Capture a enregistrer sous : captures/P13.png
BEGIN
  PKG_RESERVATION.annuler_non_payees;
END;
/
SELECT NumReserv, NumChambre, STATUT FROM V_RESERVATION_CHEF WHERE STATUT = 'ANNULEE' ORDER BY NumReserv DESC;
COMMIT;

PROMPT 
PROMPT ===== P14 : Le chef n'a pas acces au package des utilisateurs =====
-- Attendu : PLS-00201.
-- Capture a enregistrer sous : captures/P14.png
BEGIN
  PKG_UTILISATEUR.supprimer('lhamdi', 5);
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 8 : CONNEXION HOTEL_CONN
-- ******************************************************************
SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR idn3 NUMBER
VAR idn4 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT 
PROMPT ===== P14p : Preparation : un nettoyage du jour pour sbenamor =====
-- (preparation, pas de capture)
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('lhamdi', '403', 6, TRUNC(SYSDATE), 'MATIN', v);
  COMMIT;
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 9 : CONNEXION FEMME_SBENAMOR
-- ******************************************************************
ALTER SESSION SET CURRENT_SCHEMA = HOTEL;
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT 
PROMPT ===== P15 : La femme de chambre ne voit que ses nettoyages =====
-- Attendu : Uniquement les nettoyages de l'employee 6 (Ben Amor Samia).
-- Capture a enregistrer sous : captures/P15.png
SELECT * FROM V_MES_NETTOYAGES ORDER BY DATE_NETTOYAGE DESC;

PROMPT 
PROMPT ===== P16 : Elle change l'etat de son nettoyage du jour =====
-- Attendu : PROGRAMMER vers ENCOURS accepte.
-- Capture a enregistrer sous : captures/P16.png
DECLARE
  v NUMBER;
BEGIN
  SELECT MAX(IdNettoyage) INTO v FROM V_MES_NETTOYAGES WHERE DATE_NETTOYAGE = TRUNC(SYSDATE) AND EtatNet = 'PROGRAMMER';
  PKG_NETTOYAGE.modifier(v, 'sbenamor', p_etat => 'ENCOURS');
END;
/
SELECT IdNettoyage, NumChambre, EtatNet FROM V_MES_NETTOYAGES WHERE DATE_NETTOYAGE = TRUNC(SYSDATE);

PROMPT 
PROMPT ===== P17 : Elle ne peut pas affecter de nettoyage =====
-- Attendu : ORA-20010.
-- Capture a enregistrer sous : captures/P17.png
DECLARE
  v NUMBER;
BEGIN
  PKG_NETTOYAGE.ajouter('sbenamor', '204', 6, TRUNC(SYSDATE)+1, 'MATIN', v);
  DBMS_OUTPUT.PUT_LINE('>>> INATTENDU : aucune erreur');
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('>>> Erreur attendue : ' || SQLERRM);
END;
/

PROMPT 
PROMPT ===== P18 : Elle n'a pas acces aux reservations =====
-- Attendu : PLS-00201 : PKG_RESERVATION inaccessible.
-- Capture a enregistrer sous : captures/P18.png
BEGIN
  PKG_RESERVATION.annuler(16, 'sbenamor');
END;
/

ROLLBACK;

-- ******************************************************************
-- SEGMENT 10 : CONNEXION HOTEL_CONN
-- ******************************************************************
SET SERVEROUTPUT ON SIZE UNLIMITED
VAR num NUMBER
VAR num2 NUMBER
VAR idn NUMBER
VAR idn2 NUMBER
VAR idn3 NUMBER
VAR idn4 NUMBER
VAR emp NUMBER
VAR idu NUMBER
VAR rc REFCURSOR

PROMPT 
PROMPT ===== P19 : Journal des operations LDD =====
-- Attendu : Les lignes CREATE et DROP de la table TEST_LDD apparaissent dans AUDIT_LDD.
-- Capture a enregistrer sous : captures/P19.png
CREATE TABLE TEST_LDD (x NUMBER);
DROP TABLE TEST_LDD PURGE;
SELECT DATE_EVT, UTILISATEUR, EVENEMENT, TYPE_OBJET, NOM_OBJET FROM AUDIT_LDD ORDER BY IdAudit DESC;

PROMPT 
PROMPT ===== P20 : Journal des connexions =====
-- Attendu : Une ligne par connexion d'un utilisateur de l'application (nmejri, lhamdi, sbenamor).
-- Capture a enregistrer sous : captures/P20.png
SELECT DATE_CONN, UTILISATEUR, ADRESSE FROM AUDIT_CONNEXION ORDER BY IdConn DESC;

ROLLBACK;  -- fin du groupe precedent : on annule ses donnees de test

PROMPT 
PROMPT ===== J01 : Liste des jobs planifies =====
-- Attendu : Trois jobs actifs avec leur prochaine execution.
-- Capture a enregistrer sous : captures/J01.png
SELECT job_name, enabled, TO_CHAR(next_run_date, 'DD/MM/YYYY HH24:MI') AS prochaine_execution FROM user_scheduler_jobs ORDER BY job_name;

PROMPT 
PROMPT ===== J02 : Job des rappels, execute deux fois =====
-- Attendu : Premier passage : un rappel enregistre ; deuxieme passage : toujours un seul rappel.
-- Capture a enregistrer sous : captures/J02.png
BEGIN
  PKG_RESERVATION.ajouter('lhamdi', 4, '305', 2, TRUNC(SYSDATE)+1, TRUNC(SYSDATE)+2, 50, :num);
  DBMS_SCHEDULER.RUN_JOB('JOB_RAPPELS', TRUE);
END;
/
SELECT TYPE_NOTIF, NumReserv, MESSAGE FROM NOTIFICATION WHERE NumReserv = :num ORDER BY IdNotif;
BEGIN
  DBMS_SCHEDULER.RUN_JOB('JOB_RAPPELS', TRUE);
END;
/
SELECT COUNT(*) AS nb_rappels FROM NOTIFICATION WHERE NumReserv = :num AND TYPE_NOTIF = 'RAPPEL';

PROMPT 
PROMPT ===== J03 : Execution des deux autres jobs =====
-- Attendu : Les deux jobs se terminent sans erreur.
-- Capture a enregistrer sous : captures/J03.png
BEGIN
  DBMS_SCHEDULER.RUN_JOB('JOB_MAJ_STATUT_CHAMBRES', TRUE);
  DBMS_SCHEDULER.RUN_JOB('JOB_ANNULER_NON_PAYEES', TRUE);
END;
/

PROMPT 
PROMPT ===== J04 : Historique d'execution des jobs =====
-- Attendu : Les executions ont le statut SUCCEEDED.
-- Capture a enregistrer sous : captures/J04.png
SELECT job_name, status, TO_CHAR(log_date, 'DD/MM/YYYY HH24:MI:SS') AS heure FROM user_scheduler_job_run_details ORDER BY log_date DESC;

PROMPT 
PROMPT ===== J05 : Notifications enregistrees =====
-- Attendu : Nombre de confirmations et de rappels.
-- Capture a enregistrer sous : captures/J05.png
SELECT TYPE_NOTIF, COUNT(*) AS nb FROM NOTIFICATION GROUP BY TYPE_NOTIF;

ROLLBACK;
