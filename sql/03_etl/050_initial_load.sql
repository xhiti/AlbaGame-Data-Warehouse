/*
    AlbaGame DW - initial load
    ---------------------------------------------------------------------------
    Runs the ETL once and prints what each step did.
*/
USE AlbaGameDW;
GO

SET NOCOUNT ON;
GO

EXEC etl.run_all;
GO

SELECT
    l.step_name,
    l.status,
    l.rows_inserted,
    l.rows_updated,
    DATEDIFF(MILLISECOND, l.started_at, l.finished_at) AS duration_ms
FROM etl.run_log AS l
ORDER BY l.run_log_id;
GO
