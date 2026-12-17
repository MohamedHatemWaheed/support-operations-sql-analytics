/* ============================================================================
   02_create_tables.sql
   Creates the 9 tables (no foreign keys yet - they are added by
   03_constraints_indexes.sql AFTER the data load, which makes loading faster
   and lets you load in any order if you prefer).
   Re-runnable: drops existing tables first (children before parents).
   ============================================================================ */
USE TechSupportOps;
GO
SET NOCOUNT ON;
GO
-- Drop children first, then parents
DROP TABLE IF EXISTS dbo.ticket_agent_assignments;
DROP TABLE IF EXISTS dbo.ticket_breakdown;
DROP TABLE IF EXISTS dbo.ticket_status_history;
DROP TABLE IF EXISTS dbo.ticket_details;
DROP TABLE IF EXISTS dbo.customer_stability_observations;
DROP TABLE IF EXISTS dbo.tickets;
DROP TABLE IF EXISTS dbo.support_agents;
DROP TABLE IF EXISTS dbo.stability_levels;
DROP TABLE IF EXISTS dbo.customers;
GO

CREATE TABLE dbo.customers (
    customer_id       INT           NOT NULL,
    customer_name     NVARCHAR(100) NOT NULL,
    customer_segment  VARCHAR(20)   NOT NULL,
    region            VARCHAR(20)   NOT NULL,
    onboarding_date   DATE          NOT NULL,
    CONSTRAINT PK_customers PRIMARY KEY CLUSTERED (customer_id)
);

CREATE TABLE dbo.stability_levels (
    stability_status  VARCHAR(20)   NOT NULL,
    stability_rank    TINYINT       NOT NULL,
    CONSTRAINT PK_stability_levels PRIMARY KEY CLUSTERED (stability_status)
);

CREATE TABLE dbo.support_agents (
    agent_id          INT           NOT NULL,
    agent_name        NVARCHAR(100) NOT NULL,
    team              VARCHAR(30)   NOT NULL,
    region            VARCHAR(20)   NOT NULL,
    hire_date         DATE          NOT NULL,
    CONSTRAINT PK_support_agents PRIMARY KEY CLUSTERED (agent_id)
);

CREATE TABLE dbo.tickets (
    ticket_id         INT           NOT NULL,
    customer_id       INT           NOT NULL,
    created_at        DATETIME2(0)  NOT NULL,
    priority          VARCHAR(10)   NOT NULL,
    channel           VARCHAR(10)   NOT NULL,
    CONSTRAINT PK_tickets PRIMARY KEY CLUSTERED (ticket_id)
);

CREATE TABLE dbo.ticket_details (
    ticket_id         INT           NOT NULL,
    ticket_name       NVARCHAR(200) NOT NULL,
    ticket_type       VARCHAR(30)   NOT NULL,
    severity          VARCHAR(10)   NOT NULL,
    description       NVARCHAR(500) NOT NULL,
    CONSTRAINT PK_ticket_details PRIMARY KEY CLUSTERED (ticket_id)
);

CREATE TABLE dbo.ticket_status_history (
    status_event_id     INT          NOT NULL,
    ticket_id           INT          NOT NULL,
    status              VARCHAR(20)  NOT NULL,
    status_at           DATETIME2(0) NOT NULL,
    changed_by_agent_id INT          NULL,
    status_reason       VARCHAR(100) NULL,
    CONSTRAINT PK_ticket_status_history PRIMARY KEY CLUSTERED (status_event_id)
);

CREATE TABLE dbo.ticket_breakdown (
    breakdown_id          INT           NOT NULL,
    ticket_id             INT           NOT NULL,
    occurred_at           DATETIME2(0)  NOT NULL,
    breakdown_category    VARCHAR(30)   NOT NULL,
    component_name        VARCHAR(60)   NOT NULL,
    effort_minutes        INT           NOT NULL,
    cost_egp              DECIMAL(12,2) NOT NULL,
    breakdown_description NVARCHAR(300) NOT NULL,
    CONSTRAINT PK_ticket_breakdown PRIMARY KEY CLUSTERED (breakdown_id)
);

-- Sparse snapshots: composite primary key (customer_id, snapshot_date).
-- The clustered key also serves "latest observation on or before a date" look-ups.
CREATE TABLE dbo.customer_stability_observations (
    customer_id       INT           NOT NULL,
    snapshot_date     DATE          NOT NULL,
    stability_status  VARCHAR(20)   NOT NULL,
    CONSTRAINT PK_customer_stability_observations PRIMARY KEY CLUSTERED (customer_id, snapshot_date)
);

CREATE TABLE dbo.ticket_agent_assignments (
    assignment_id     INT           NOT NULL,
    ticket_id         INT           NOT NULL,
    agent_id          INT           NOT NULL,
    started_at        DATETIME2(0)  NOT NULL,
    ended_at          DATETIME2(0)  NULL,      -- NULL = still active at the analytical cutoff
    CONSTRAINT PK_ticket_agent_assignments PRIMARY KEY CLUSTERED (assignment_id)
);
GO
SELECT t.name AS table_name, COUNT(c.column_id) AS column_count
FROM sys.tables AS t
JOIN sys.columns AS c ON c.object_id = t.object_id
WHERE SCHEMA_NAME(t.schema_id) = 'dbo'
GROUP BY t.name
ORDER BY t.name;
GO
