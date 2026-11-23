/*
    Test helpers
    ---------------------------------------------------------------------------
    A deliberately small harness: one assertion procedure that prints a line
    when a check passes and throws when it fails. Run through sqlcmd -b, the
    first failure stops the run with a non-zero exit code, which is all CI needs.
*/
USE AlbaGameDW;
GO

IF SCHEMA_ID(N'test') IS NULL
    EXEC (N'CREATE SCHEMA test AUTHORIZATION dbo;');
GO

CREATE OR ALTER PROCEDURE test.assert_equal
    @test_name NVARCHAR(200),
    @expected  DECIMAL(38, 4),
    @actual    DECIMAL(38, 4)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @message NVARCHAR(2048);

    IF @expected = @actual
    BEGIN
        PRINT N'  ok      ' + @test_name;
        RETURN;
    END;

    SET @message = CONCAT(
        N'FAILED  ', @test_name,
        N' - expected ', COALESCE(CONVERT(NVARCHAR(50), @expected), N'NULL'),
        N', got ', COALESCE(CONVERT(NVARCHAR(50), @actual), N'NULL')
    );

    THROW 50001, @message, 1;
END;
GO
