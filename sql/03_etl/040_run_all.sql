/*
    AlbaGame DW - ETL orchestration
    ---------------------------------------------------------------------------
    etl.run_all runs every load in dependency order (dimensions before facts,
    facts before aggregates) and writes one etl.run_log row per step.

    If a step fails, the failure is logged with its error message and re-thrown,
    so a scheduler (SQL Agent, cron + sqlcmd, CI) sees a non-zero exit.
*/
USE AlbaGameDW;
GO

CREATE OR ALTER PROCEDURE etl.run_all
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @run_id        UNIQUEIDENTIFIER = NEWID();
    DECLARE @step_name     VARCHAR(100);
    DECLARE @started_at    DATETIME2(3);
    DECLARE @rows_inserted INT;
    DECLARE @rows_updated  INT;
    DECLARE @error_message NVARCHAR(2048);

    BEGIN TRY
        SET @step_name = 'load_dim_date';
        SET @started_at = SYSUTCDATETIME();
        SET @rows_updated = NULL;
        EXEC etl.load_dim_date @rows_inserted = @rows_inserted OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;

        SET @step_name = 'load_dim_customer';
        SET @started_at = SYSUTCDATETIME();
        EXEC etl.load_dim_customer @rows_inserted = @rows_inserted OUTPUT, @rows_updated = @rows_updated OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;

        SET @step_name = 'load_dim_store';
        SET @started_at = SYSUTCDATETIME();
        EXEC etl.load_dim_store @rows_inserted = @rows_inserted OUTPUT, @rows_updated = @rows_updated OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;

        SET @step_name = 'load_dim_product';
        SET @started_at = SYSUTCDATETIME();
        EXEC etl.load_dim_product @rows_inserted = @rows_inserted OUTPUT, @rows_updated = @rows_updated OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;

        SET @step_name = 'load_fact_sales';
        SET @started_at = SYSUTCDATETIME();
        SET @rows_updated = NULL;
        EXEC etl.load_fact_sales @rows_inserted = @rows_inserted OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;

        SET @step_name = 'load_fact_sales_daily';
        SET @started_at = SYSUTCDATETIME();
        EXEC etl.load_fact_sales_daily @rows_inserted = @rows_inserted OUTPUT;
        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'succeeded', @started_at = @started_at,
            @rows_inserted = @rows_inserted, @rows_updated = @rows_updated;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @error_message = ERROR_MESSAGE();

        EXEC etl.log_step
            @run_id = @run_id, @step_name = @step_name, @status = 'failed', @started_at = @started_at,
            @error_message = @error_message;

        THROW;
    END CATCH;
END;
GO
