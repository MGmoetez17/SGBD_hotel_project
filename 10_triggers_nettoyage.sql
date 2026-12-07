-------------------- 1. Business rules (5 rooms per half-day, reason for a 2nd cleaning) --------------------
CREATE OR REPLACE TRIGGER TRG_NETTOYAGE_REGLES
AFTER INSERT OR UPDATE ON NETTOYAGE
BEGIN
    -- max 5 different rooms per employee and per half-day
    FOR x IN (SELECT IdEmploye, TRUNC(DATE_NETTOYAGE) jour, DEMI_JOURNEE
              FROM NETTOYAGE
              WHERE ANNULE = 'N' AND DATE_NETTOYAGE >= TRUNC(SYSDATE)
              GROUP BY IdEmploye, TRUNC(DATE_NETTOYAGE), DEMI_JOURNEE
              HAVING COUNT(DISTINCT NumChambre) > 5) LOOP
        PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_MAX_CHAMBRES_DEMIJ,
                            'employe ' || x.IdEmploye || ', ' || TO_CHAR(x.jour, 'DD/MM/YYYY') || ' ' || x.DEMI_JOURNEE);
    END LOOP;

    -- same room cleaned again the same day by the same employee: a reason is mandatory
    FOR x IN (SELECT NumChambre, IdEmploye, TRUNC(DATE_NETTOYAGE) jour
              FROM NETTOYAGE
              WHERE ANNULE = 'N' AND DATE_NETTOYAGE >= TRUNC(SYSDATE)
              GROUP BY NumChambre, IdEmploye, TRUNC(DATE_NETTOYAGE)
              HAVING COUNT(*) > 1 AND COUNT(OBSERVATION) < COUNT(*) - 1) LOOP
        PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_OBSERVATION_REQUISE,
                            'chambre ' || x.NumChambre || ', employe ' || x.IdEmploye);
    END LOOP;
END;
/

-------------------- 2. State flow + untouchable columns --------------------
CREATE OR REPLACE TRIGGER TRG_NETTOYAGE_MODIF
BEFORE UPDATE ON NETTOYAGE
FOR EACH ROW
BEGIN
    -- only number, state, observation (and the cancel flag) may change
    IF :OLD.NumChambre <> :NEW.NumChambre OR :OLD.IdEmploye <> :NEW.IdEmploye
       OR :OLD.DATE_NETTOYAGE <> :NEW.DATE_NETTOYAGE OR :OLD.DEMI_JOURNEE <> :NEW.DEMI_JOURNEE THEN
        PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_CHAMP_NON_MODIFIABLE);
    END IF;

    -- PROGRAMMER -> ENCOURS -> TERMINER, in this order only
    IF :OLD.EtatNet <> :NEW.EtatNet THEN
        IF NOT ((:OLD.EtatNet = 'PROGRAMMER' AND :NEW.EtatNet = 'ENCOURS')
             OR (:OLD.EtatNet = 'ENCOURS'    AND :NEW.EtatNet = 'TERMINER')) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_ETAT_INVALIDE, :OLD.EtatNet || ' -> ' || :NEW.EtatNet);
        END IF;
        -- ENCOURS -> TERMINER only on the day itself
        IF :NEW.EtatNet = 'TERMINER' AND TRUNC(:OLD.DATE_NETTOYAGE) <> TRUNC(SYSDATE) THEN
            PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_MODIF_AUTRE_JOUR);
        END IF;
    END IF;
END;
/

-------------------- 3. No physical delete --------------------
CREATE OR REPLACE TRIGGER TRG_NETTOYAGE_NO_DELETE
BEFORE DELETE ON NETTOYAGE
FOR EACH ROW
BEGIN
    PKG_MESSAGES.erreur(PKG_MESSAGES.ERR_SUPPRESSION_INTERDITE, 'nettoyage ' || :OLD.IdNettoyage);
END;
/