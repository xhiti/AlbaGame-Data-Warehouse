/*
    AlbaGame DW - ETL run log
    ---------------------------------------------------------------------------
    One row per step per run: what ran, how long it took, how many rows it
    touched and, if it failed, why.
*/
USE AlbaGameDW;
GO

CREATE TABLE etl.run_log
(
    run_log_id    INT IDENTITY(1, 1) NOT NULL,
    run_id        UNIQUEIDENTIFIER   NOT NULL,
    step_name     VARCHAR(100)       NOT NULL,
    status        VARCHAR(10)        NOT NULL,
    rows_inserted INT                NULL,
    rows_updated  INT                NULL,
    started_at    DATETIME2(3)       NOT NULL,
    finished_at   DATETIME2(3)       NOT NULL CONSTRAINT df_run_log_finished_at DEFAULT (SYSUTCDATETIME()),
    error_message NVARCHAR(2048)     NULL,
    CONSTRAINT pk_run_log PRIMARY KEY CLUSTERED (run_log_id),
    CONSTRAINT ck_run_log_status CHECK (status IN ('succeeded', 'failed'))
);
GO

CREATE NONCLUSTERED INDEX ix_run_log_run_id ON etl.run_log (run_id);
GO

CREATE OR ALTER PROCEDURE etl.log_step
    @run_id        UNIQUEIDENTIFIER,
    @step_name     VARCHAR(100),
    @status        VARCHAR(10),
    @started_at    DATETIME2(3),
    @rows_inserted INT = NULL,
    @rows_updated  INT = NULL,
    @error_message NVARCHAR(2048) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO etl.run_log
        (run_id, step_name, status, rows_inserted, rows_updated, started_at, error_message)
    VALUES
        (@run_id, @step_name, @status, @rows_inserted, @rows_updated, @started_at, @error_message);
END;
GO
