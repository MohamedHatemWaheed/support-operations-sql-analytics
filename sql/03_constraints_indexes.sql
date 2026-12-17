/* ============================================================================
   03_constraints_indexes.sql
   Run AFTER the data has been loaded. Adds foreign keys, CHECK constraints and
   supporting indexes. If a statement fails, the data violates the constraint:
   re-check the load (see load_instructions.md) - the shipped CSV files satisfy
   all of these constraints.
   Re-runnable: objects are dropped if they already exist.
   ============================================================================ */
USE TechSupportOps;
GO
SET NOCOUNT ON;
GO
/* ---------- drop existing (idempotent) ---------- */
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER TABLE dbo.' + QUOTENAME(OBJECT_NAME(parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';' + CHAR(10)
FROM sys.foreign_keys WHERE SCHEMA_NAME(schema_id) = 'dbo';
SELECT @sql += N'ALTER TABLE dbo.' + QUOTENAME(OBJECT_NAME(parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';' + CHAR(10)
FROM sys.check_constraints WHERE name LIKE 'CK[_]%';
EXEC sys.sp_executesql @sql;
GO
DROP INDEX IF EXISTS IX_tickets_customer_created   ON dbo.tickets;
DROP INDEX IF EXISTS IX_status_ticket_at           ON dbo.ticket_status_history;
DROP INDEX IF EXISTS IX_breakdown_ticket_occurred  ON dbo.ticket_breakdown;
DROP INDEX IF EXISTS IX_assignments_ticket_started ON dbo.ticket_agent_assignments;
DROP INDEX IF EXISTS IX_assignments_agent          ON dbo.ticket_agent_assignments;
GO

/* ---------- foreign keys ---------- */
ALTER TABLE dbo.tickets ADD CONSTRAINT FK_tickets_customers
    FOREIGN KEY (customer_id) REFERENCES dbo.customers (customer_id);
ALTER TABLE dbo.ticket_details ADD CONSTRAINT FK_ticket_details_tickets
    FOREIGN KEY (ticket_id) REFERENCES dbo.tickets (ticket_id);
ALTER TABLE dbo.ticket_status_history ADD CONSTRAINT FK_status_history_tickets
    FOREIGN KEY (ticket_id) REFERENCES dbo.tickets (ticket_id);
ALTER TABLE dbo.ticket_status_history ADD CONSTRAINT FK_status_history_agents
    FOREIGN KEY (changed_by_agent_id) REFERENCES dbo.support_agents (agent_id);
ALTER TABLE dbo.ticket_breakdown ADD CONSTRAINT FK_breakdown_tickets
    FOREIGN KEY (ticket_id) REFERENCES dbo.tickets (ticket_id);
ALTER TABLE dbo.customer_stability_observations ADD CONSTRAINT FK_observations_customers
    FOREIGN KEY (customer_id) REFERENCES dbo.customers (customer_id);
ALTER TABLE dbo.customer_stability_observations ADD CONSTRAINT FK_observations_levels
    FOREIGN KEY (stability_status) REFERENCES dbo.stability_levels (stability_status);
ALTER TABLE dbo.ticket_agent_assignments ADD CONSTRAINT FK_assignments_tickets
    FOREIGN KEY (ticket_id) REFERENCES dbo.tickets (ticket_id);
ALTER TABLE dbo.ticket_agent_assignments ADD CONSTRAINT FK_assignments_agents
    FOREIGN KEY (agent_id) REFERENCES dbo.support_agents (agent_id);
GO

/* ---------- check constraints ---------- */
ALTER TABLE dbo.customers ADD CONSTRAINT CK_customers_segment
    CHECK (customer_segment IN ('Enterprise','Large','Medium','Small'));
ALTER TABLE dbo.customers ADD CONSTRAINT CK_customers_region
    CHECK (region IN ('Cairo','Giza','Alexandria','Delta','Upper Egypt'));
ALTER TABLE dbo.stability_levels ADD CONSTRAINT CK_stability_rank
    CHECK (stability_rank BETWEEN 1 AND 5);
ALTER TABLE dbo.tickets ADD CONSTRAINT CK_tickets_priority
    CHECK (priority IN ('Low','Medium','High','Critical'));
ALTER TABLE dbo.tickets ADD CONSTRAINT CK_tickets_channel
    CHECK (channel IN ('Email','Portal','Phone','API'));
ALTER TABLE dbo.ticket_details ADD CONSTRAINT CK_details_severity
    CHECK (severity IN ('Sev1','Sev2','Sev3','Sev4'));
ALTER TABLE dbo.ticket_status_history ADD CONSTRAINT CK_status_values
    CHECK (status IN ('Created','Assigned','In Progress','Pending Customer','Escalated','Resolved','Closed','Reopened','Cancelled'));
ALTER TABLE dbo.ticket_breakdown ADD CONSTRAINT CK_breakdown_effort CHECK (effort_minutes > 0);
ALTER TABLE dbo.ticket_breakdown ADD CONSTRAINT CK_breakdown_cost   CHECK (cost_egp >= 0);
ALTER TABLE dbo.ticket_agent_assignments ADD CONSTRAINT CK_assignments_interval
    CHECK (ended_at IS NULL OR ended_at > started_at);
GO

/* ---------- supporting indexes ---------- */
CREATE NONCLUSTERED INDEX IX_tickets_customer_created
    ON dbo.tickets (customer_id, created_at) INCLUDE (priority, channel);
CREATE NONCLUSTERED INDEX IX_status_ticket_at
    ON dbo.ticket_status_history (ticket_id, status_at) INCLUDE (status, status_event_id, changed_by_agent_id);
CREATE NONCLUSTERED INDEX IX_breakdown_ticket_occurred
    ON dbo.ticket_breakdown (ticket_id, occurred_at) INCLUDE (breakdown_category, effort_minutes, cost_egp);
CREATE NONCLUSTERED INDEX IX_assignments_ticket_started
    ON dbo.ticket_agent_assignments (ticket_id, started_at, ended_at) INCLUDE (agent_id);
CREATE NONCLUSTERED INDEX IX_assignments_agent
    ON dbo.ticket_agent_assignments (agent_id, started_at, ended_at) INCLUDE (ticket_id);
GO
-- The clustered PK (customer_id, snapshot_date) on customer_stability_observations already supports
-- "latest observation on or before a date" look-ups, so no extra index is created for it.

UPDATE STATISTICS dbo.tickets; UPDATE STATISTICS dbo.ticket_status_history;
UPDATE STATISTICS dbo.ticket_breakdown; UPDATE STATISTICS dbo.ticket_agent_assignments;
UPDATE STATISTICS dbo.customer_stability_observations;
GO
PRINT 'Constraints and indexes created.';
GO
