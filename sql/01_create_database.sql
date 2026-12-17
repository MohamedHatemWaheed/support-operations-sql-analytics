/* ============================================================================
   01_create_database.sql
   Technical Support Operations - Advanced SQL Case Study (SQL Server 2019+)
   Creates the training database. Safe to run more than once.
   Run in SSMS / sqlcmd as a login that is allowed to create databases.
   ============================================================================ */
SET NOCOUNT ON;
GO
IF DB_ID(N'TechSupportOps') IS NULL
BEGIN
    CREATE DATABASE TechSupportOps;
    PRINT 'Database TechSupportOps created.';
END
ELSE
    PRINT 'Database TechSupportOps already exists - nothing to do.';
GO
-- Keep the default collation of your server unless your instructor says otherwise.
-- The exercises do not depend on case-sensitive comparisons.
USE TechSupportOps;
GO
SELECT DB_NAME() AS current_database, SERVERPROPERTY('ProductVersion') AS sql_server_version;
GO
