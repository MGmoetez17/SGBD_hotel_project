BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_MAJ_STATUT_CHAMBRES',
        job_type        => 'STORED_PROCEDURE',
        job_action      => 'MAJ_STATUT_CHAMBRES',
        repeat_interval => 'FREQ=DAILY;BYHOUR=0;BYMINUTE=5',
        enabled         => TRUE,
        comments        => 'Synchronise le statut des chambres avec les sejours en cours');

    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_ANNULER_NON_PAYEES',
        job_type        => 'STORED_PROCEDURE',
        job_action      => 'PKG_RESERVATION.ANNULER_NON_PAYEES',
        repeat_interval => 'FREQ=DAILY;BYHOUR=18;BYMINUTE=0',
        enabled         => TRUE,
        comments        => 'Annule les reservations dont l''acompte n''est pas paye le jour d''arrivee');

    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'JOB_RAPPELS',
        job_type        => 'STORED_PROCEDURE',
        job_action      => 'PKG_RESERVATION.ENVOYER_RAPPELS',
        repeat_interval => 'FREQ=DAILY;BYHOUR=9;BYMINUTE=0',
        enabled         => TRUE,
        comments        => 'Rappel la veille de l''arrivee');
END;
/