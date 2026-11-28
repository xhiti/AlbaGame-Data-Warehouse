/*
    AlbaGame DW - database
    ---------------------------------------------------------------------------
    Creates the warehouse database from a clean slate.

    WARNING: this script drops AlbaGameDW if it already exists. Everything in it
    can be rebuilt from the source system by running the scripts again.
*/
USE master;
GO

IF DB_ID(N'AlbaGameDW') IS NOT NULL
BEGIN
    ALTER DATABASE AlbaGameDW SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AlbaGameDW;
END;
GO

CREATE DATABASE AlbaGameDW;
GO

-- Warehouse-friendly settings: bulk loads do not need point-in-time recovery,
-- and statistics should look after themselves.
ALTER DATABASE AlbaGameDW SET RECOVERY SIMPLE;
ALTER DATABASE AlbaGameDW SET AUTO_SHRINK OFF;
ALTER DATABASE AlbaGameDW SET AUTO_CREATE_STATISTICS ON;
ALTER DATABASE AlbaGameDW SET AUTO_UPDATE_STATISTICS ON;
GO
