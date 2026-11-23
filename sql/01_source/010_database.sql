/*
    AlbaGame OLTP - database
    ---------------------------------------------------------------------------
    Creates the operational (source) database from a clean slate.

    WARNING: this script drops AlbaGameOLTP if it already exists. The database
    is a reproducible fixture for the warehouse, not a place to keep data.
*/
USE master;
GO

IF DB_ID(N'AlbaGameOLTP') IS NOT NULL
BEGIN
    ALTER DATABASE AlbaGameOLTP SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AlbaGameOLTP;
END;
GO

CREATE DATABASE AlbaGameOLTP;
GO

ALTER DATABASE AlbaGameOLTP SET RECOVERY SIMPLE;
GO
