-------------------- 1. No duplicate clients --------------------
CREATE OR REPLACE TRIGGER TRG_CLIENT_DOUBLON
BEFORE INSERT ON CLIENT
FOR EACH ROW
DECLARE
    v_nb NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_nb
    FROM CLIENT
    WHERE TypeClt = :NEW.TypeClt
      AND UPPER(TRIM(NomClt)) = UPPER(TRIM(:NEW.NomClt))
      AND NVL(UPPER(TRIM(PrenomClt)), '-') = NVL(UPPER(TRIM(:NEW.PrenomClt)), '-');
    IF v_nb > 0 THEN
        PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CLIENT_DOUBLON,
                            TRIM(:NEW.NomClt || ' ' || :NEW.PrenomClt));
    END IF;
END;
/

-------------------- 2. Reservation status flow --------------------
CREATE OR REPLACE TRIGGER TRG_RESERV_STATUT_FLOW
BEFORE UPDATE OF STATUT ON RESERVATION
FOR EACH ROW
WHEN (OLD.STATUT <> NEW.STATUT)
BEGIN
    IF NOT (:OLD.STATUT = 'CONFIRMEE' AND :NEW.STATUT IN ('TERMINEE', 'ANNULEE')) THEN
        PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_TRANSITION_STATUT,
                            :OLD.STATUT || ' -> ' || :NEW.STATUT);
    END IF;
END;
/

-------------------- 3. History of changes --------------------
CREATE OR REPLACE TRIGGER TRG_RESERV_HISTORIQUE
AFTER UPDATE ON RESERVATION
FOR EACH ROW
BEGIN
    IF :OLD.STATUT <> 'ANNULEE' AND :NEW.STATUT = 'ANNULEE' THEN
        INSERT INTO MOUVEMENTS_RESERVATION
            (IdMouvement, DATE_MOUVEMENT, TYPE_MOUVEMENT, NumReserv, IdClt,
             MONTANT_RESERV, DATE_DEB, DATE_FIN)
        VALUES (SEQ_MOUVEMENT.NEXTVAL, SYSDATE, 'ANNULATION', :OLD.NumReserv, :OLD.IdClt,
                :OLD.MONTANT_RESERV, :OLD.DATE_ARRIVEE, :OLD.DATE_DEPART);
    ELSIF :NEW.STATUT = :OLD.STATUT
          AND (:OLD.DATE_ARRIVEE <> :NEW.DATE_ARRIVEE OR :OLD.DATE_DEPART <> :NEW.DATE_DEPART) THEN
        INSERT INTO MOUVEMENTS_RESERVATION
            (IdMouvement, DATE_MOUVEMENT, TYPE_MOUVEMENT, NumReserv, IdClt,
             MONTANT_RESERV, DATE_DEB, DATE_FIN)
        VALUES (SEQ_MOUVEMENT.NEXTVAL, SYSDATE, 'MODIFICATION', :OLD.NumReserv, :OLD.IdClt,
                :OLD.MONTANT_RESERV, :OLD.DATE_ARRIVEE, :OLD.DATE_DEPART);
    END IF;
END;
/

-------------------- 4. Room status follows the reservation --------------------
CREATE OR REPLACE TRIGGER TRG_RESERV_STATUT_CHAMBRE
AFTER INSERT OR UPDATE ON RESERVATION
FOR EACH ROW
BEGIN
    IF :NEW.STATUT = 'CONFIRMEE'
       AND TRUNC(:NEW.DATE_ARRIVEE) <= TRUNC(SYSDATE)
       AND TRUNC(:NEW.DATE_DEPART)  >  TRUNC(SYSDATE) THEN
        -- stay in progress: room occupied
        UPDATE CHAMBRE SET STATUT = 'OCCUPEE'
        WHERE NumChambre = :NEW.NumChambre AND STATUT = 'DISPONIBLE';
    ELSIF UPDATING
          AND :OLD.STATUT = 'CONFIRMEE' AND :NEW.STATUT IN ('TERMINEE', 'ANNULEE')
          AND TRUNC(:OLD.DATE_ARRIVEE) <= TRUNC(SYSDATE) THEN
        -- stay over (or cancelled while in progress): room available again
        UPDATE CHAMBRE SET STATUT = 'DISPONIBLE'
        WHERE NumChambre = :NEW.NumChambre AND STATUT = 'OCCUPEE';
    END IF;
END;
/

-------------------- 5. Daily resync (for changes caused by the calendar, not by a DML) --------------------
CREATE OR REPLACE PROCEDURE MAJ_STATUT_CHAMBRES IS
BEGIN
    UPDATE CHAMBRE c SET STATUT = 'OCCUPEE'
    WHERE c.STATUT = 'DISPONIBLE'
      AND EXISTS (SELECT 1 FROM RESERVATION r
                  WHERE r.NumChambre = c.NumChambre AND r.STATUT = 'CONFIRMEE'
                    AND TRUNC(r.DATE_ARRIVEE) <= TRUNC(SYSDATE)
                    AND TRUNC(r.DATE_DEPART)  >  TRUNC(SYSDATE));

    UPDATE CHAMBRE c SET STATUT = 'DISPONIBLE'
    WHERE c.STATUT = 'OCCUPEE'
      AND NOT EXISTS (SELECT 1 FROM RESERVATION r
                      WHERE r.NumChambre = c.NumChambre AND r.STATUT = 'CONFIRMEE'
                        AND TRUNC(r.DATE_ARRIVEE) <= TRUNC(SYSDATE)
                        AND TRUNC(r.DATE_DEPART)  >  TRUNC(SYSDATE));
END MAJ_STATUT_CHAMBRES;
/