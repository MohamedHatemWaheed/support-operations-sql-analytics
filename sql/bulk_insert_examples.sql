/* ============================================================================
   bulk_insert_examples.sql  - OPTIONAL alternative to tools/load_sqlserver.py
   Loads the 9 CSV files with BULK INSERT. Prerequisites:
     * run 01_create_database.sql and 02_create_tables.sql first;
     * the CSV folder must be readable BY THE SQL SERVER SERVICE ACCOUNT (not by you): use a local
       folder on the machine that runs SQL Server, e.g. C:\TechSupportData\ ;
     * FORMAT = 'CSV' needs SQL Server 2017 or later; the files are UTF-8 (CODEPAGE = '65001').
   Edit @folder below. Load order matters only after 03_constraints_indexes.sql was run (it should not
   have been yet): parents first is the safe order and is used here.
   NOTE: not executed against a real SQL Server by the author - verify with 04_validation_queries.sql.
   ============================================================================ */
USE TechSupportOps;
GO
SET NOCOUNT ON;
GO
DECLARE @folder NVARCHAR(260) = N'D:\Data analysis\Giza Systems\sql project\project 1\Technical_Support_SQL_Student\data\';-- <== change me (trailing backslash required)
DECLARE @sql NVARCHAR(MAX);
DECLARE @t SYSNAME;

DECLARE load_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT t FROM (VALUES (1,'customers'),(2,'stability_levels'),(3,'support_agents'),(4,'tickets'),(5,'ticket_details'),(6,'ticket_status_history'),(7,'ticket_breakdown'),(8,'customer_stability_observations'),(9,'ticket_agent_assignments')) AS v(ord, t) ORDER BY ord;
OPEN load_cursor; FETCH NEXT FROM load_cursor INTO @t;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'BULK INSERT dbo.' + QUOTENAME(@t) + N' FROM ''' + @folder + @t + N'.csv''
                WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'',
                      CODEPAGE = ''65001'', FIELDQUOTE = ''"'', TABLOCK, KEEPNULLS);';
    PRINT @sql;
    EXEC sys.sp_executesql @sql;
    FETCH NEXT FROM load_cursor INTO @t;
END
CLOSE load_cursor; DEALLOCATE load_cursor;
GO
-- Empty CSV fields in nullable columns (ended_at, changed_by_agent_id, status_reason) are loaded as NULL (KEEPNULLS).
-- Afterwards run 03_constraints_indexes.sql and 04_validation_queries.sql.
