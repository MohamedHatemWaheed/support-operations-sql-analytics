/* ============================================================================
   04_validation_queries.sql
   Post-load data-quality checks for TechSupportOps (SQL Server 2019+).
   Run after 01-03 and the data load. Every check in Part B must return
   violations = 0 (status PASS). Part A lists the row counts you should see.
   These checks verify the LOAD and the data contract; they do not reveal
   answers to any exercise question.
   ============================================================================ */
USE TechSupportOps;
GO
SET NOCOUNT ON;
GO

/* ---------------------------- Part A: row counts --------------------------- */
SELECT t.table_name, t.actual_rows, t.expected_rows,
       CASE WHEN t.actual_rows = t.expected_rows THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
    SELECT 'customers'                       AS table_name, (SELECT COUNT(*) FROM dbo.customers)                       AS actual_rows, 200   AS expected_rows UNION ALL
    SELECT 'tickets',                                       (SELECT COUNT(*) FROM dbo.tickets),                                       3500 UNION ALL
    SELECT 'ticket_details',                                (SELECT COUNT(*) FROM dbo.ticket_details),                                3272 UNION ALL
    SELECT 'ticket_status_history',                         (SELECT COUNT(*) FROM dbo.ticket_status_history),                         21242 UNION ALL
    SELECT 'ticket_breakdown',                              (SELECT COUNT(*) FROM dbo.ticket_breakdown),                              10995 UNION ALL
    SELECT 'stability_levels',                              (SELECT COUNT(*) FROM dbo.stability_levels),                              5 UNION ALL
    SELECT 'customer_stability_observations',              (SELECT COUNT(*) FROM dbo.customer_stability_observations),               13509 UNION ALL
    SELECT 'support_agents',                                (SELECT COUNT(*) FROM dbo.support_agents),                                30 UNION ALL
    SELECT 'ticket_agent_assignments',                      (SELECT COUNT(*) FROM dbo.ticket_agent_assignments),                      3899
) AS t
ORDER BY t.table_name;
GO

/* ------------------------ Part B: integrity checks ------------------------- */
DECLARE @cutoff DATETIME2(0) = '2025-07-01 00:00:00';   -- exclusive analytical cutoff
DECLARE @start  DATETIME2(0) = '2025-01-01 00:00:00';

WITH ev AS (   -- status events with their predecessor inside the same ticket
    SELECT h.status_event_id, h.ticket_id, h.status, h.status_at,
           LAG(h.status)          OVER (PARTITION BY h.ticket_id ORDER BY h.status_at, h.status_event_id) AS prev_status,
           LAG(h.status_at)       OVER (PARTITION BY h.ticket_id ORDER BY h.status_at, h.status_event_id) AS prev_status_at,
           LAG(h.status_event_id) OVER (PARTITION BY h.ticket_id ORDER BY h.status_at, h.status_event_id) AS prev_event_id
    FROM dbo.ticket_status_history AS h
),
allowed (from_status, to_status) AS (   -- documented workflow state machine
    SELECT 'Created','Assigned'            UNION ALL SELECT 'Created','Cancelled'
    UNION ALL SELECT 'Assigned','In Progress'   UNION ALL SELECT 'Assigned','Cancelled'
    UNION ALL SELECT 'In Progress','Pending Customer' UNION ALL SELECT 'In Progress','Escalated'
    UNION ALL SELECT 'In Progress','Resolved'   UNION ALL SELECT 'In Progress','Cancelled'
    UNION ALL SELECT 'Pending Customer','In Progress' UNION ALL SELECT 'Pending Customer','Cancelled'
    UNION ALL SELECT 'Escalated','In Progress'  UNION ALL SELECT 'Escalated','Resolved'
    UNION ALL SELECT 'Escalated','Pending Customer'
    UNION ALL SELECT 'Resolved','Closed'        UNION ALL SELECT 'Resolved','Reopened'
    UNION ALL SELECT 'Closed','Reopened'
    UNION ALL SELECT 'Reopened','Assigned'      UNION ALL SELECT 'Reopened','In Progress'
),
checks AS (
    /* ---- referential integrity (works even if foreign keys were not created) ---- */
    SELECT 'tickets without customer' AS check_name,
           (SELECT COUNT(*) FROM dbo.tickets t WHERE NOT EXISTS (SELECT 1 FROM dbo.customers c WHERE c.customer_id = t.customer_id)) AS violations
    UNION ALL SELECT 'ticket_details without ticket',
           (SELECT COUNT(*) FROM dbo.ticket_details d WHERE NOT EXISTS (SELECT 1 FROM dbo.tickets t WHERE t.ticket_id = d.ticket_id))
    UNION ALL SELECT 'status events without ticket',
           (SELECT COUNT(*) FROM dbo.ticket_status_history h WHERE NOT EXISTS (SELECT 1 FROM dbo.tickets t WHERE t.ticket_id = h.ticket_id))
    UNION ALL SELECT 'status events with unknown agent',
           (SELECT COUNT(*) FROM dbo.ticket_status_history h WHERE h.changed_by_agent_id IS NOT NULL
                   AND NOT EXISTS (SELECT 1 FROM dbo.support_agents a WHERE a.agent_id = h.changed_by_agent_id))
    UNION ALL SELECT 'breakdown events without ticket',
           (SELECT COUNT(*) FROM dbo.ticket_breakdown b WHERE NOT EXISTS (SELECT 1 FROM dbo.tickets t WHERE t.ticket_id = b.ticket_id))
    UNION ALL SELECT 'observations without customer',
           (SELECT COUNT(*) FROM dbo.customer_stability_observations o WHERE NOT EXISTS (SELECT 1 FROM dbo.customers c WHERE c.customer_id = o.customer_id))
    UNION ALL SELECT 'observations with unknown stability label',
           (SELECT COUNT(*) FROM dbo.customer_stability_observations o WHERE NOT EXISTS (SELECT 1 FROM dbo.stability_levels l WHERE l.stability_status = o.stability_status))
    UNION ALL SELECT 'assignments without ticket',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments a WHERE NOT EXISTS (SELECT 1 FROM dbo.tickets t WHERE t.ticket_id = a.ticket_id))
    UNION ALL SELECT 'assignments without agent',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments a WHERE NOT EXISTS (SELECT 1 FROM dbo.support_agents s WHERE s.agent_id = a.agent_id))

    /* ---- reference data ---- */
    UNION ALL SELECT 'stability_levels not exactly the 5 documented rows',
           (SELECT CASE WHEN COUNT(*) = 5
                         AND SUM(CASE WHEN (stability_status = 'very stable'   AND stability_rank = 1)
                                        OR (stability_status = 'stable'        AND stability_rank = 2)
                                        OR (stability_status = 'natural'       AND stability_rank = 3)
                                        OR (stability_status = 'unstable'      AND stability_rank = 4)
                                        OR (stability_status = 'very unstable' AND stability_rank = 5) THEN 1 ELSE 0 END) = 5
                        THEN 0 ELSE 1 END
            FROM dbo.stability_levels)

    /* ---- time window / cutoff ---- */
    UNION ALL SELECT 'tickets outside [2025-01-01, cutoff)',
           (SELECT COUNT(*) FROM dbo.tickets WHERE created_at < @start OR created_at >= @cutoff)
    UNION ALL SELECT 'status events at/after cutoff',
           (SELECT COUNT(*) FROM dbo.ticket_status_history WHERE status_at >= @cutoff OR status_at < @start)
    UNION ALL SELECT 'breakdown events at/after cutoff',
           (SELECT COUNT(*) FROM dbo.ticket_breakdown WHERE occurred_at >= @cutoff OR occurred_at < @start)
    UNION ALL SELECT 'observations outside the reference period',
           (SELECT COUNT(*) FROM dbo.customer_stability_observations WHERE snapshot_date < '2025-01-01' OR snapshot_date >= '2025-07-01')
    UNION ALL SELECT 'assignments starting/ending at or after cutoff',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments WHERE started_at >= @cutoff OR ended_at >= @cutoff)

    /* ---- ticket lifecycle ---- */
    UNION ALL SELECT 'tickets without exactly one Created event',
           (SELECT COUNT(*) FROM dbo.tickets t
             WHERE (SELECT COUNT(*) FROM dbo.ticket_status_history h WHERE h.ticket_id = t.ticket_id AND h.status = 'Created') <> 1)
    UNION ALL SELECT 'Created event not equal to tickets.created_at',
           (SELECT COUNT(*) FROM dbo.ticket_status_history h JOIN dbo.tickets t ON t.ticket_id = h.ticket_id
             WHERE h.status = 'Created' AND h.status_at <> t.created_at)
    UNION ALL SELECT 'tickets whose first event is not Created',
           (SELECT COUNT(*) FROM ev WHERE prev_status IS NULL AND status <> 'Created')
    UNION ALL SELECT 'events not strictly increasing in time within a ticket',
           (SELECT COUNT(*) FROM ev WHERE prev_status_at IS NOT NULL AND status_at <= prev_status_at)
    UNION ALL SELECT 'event ids not increasing with time within a ticket',
           (SELECT COUNT(*) FROM ev WHERE prev_event_id IS NOT NULL AND status_event_id <= prev_event_id)
    UNION ALL SELECT 'illegal workflow transitions',
           (SELECT COUNT(*) FROM ev
             WHERE prev_status IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM allowed a WHERE a.from_status = ev.prev_status AND a.to_status = ev.status))

    /* ---- breakdown work ---- */
    UNION ALL SELECT 'breakdown before ticket creation',
           (SELECT COUNT(*) FROM dbo.ticket_breakdown b JOIN dbo.tickets t ON t.ticket_id = b.ticket_id WHERE b.occurred_at < t.created_at)
    UNION ALL SELECT 'breakdown with non-positive effort or negative cost',
           (SELECT COUNT(*) FROM dbo.ticket_breakdown WHERE effort_minutes <= 0 OR cost_egp < 0)

    /* ---- customers ---- */
    UNION ALL SELECT 'tickets created before customer onboarding',
           (SELECT COUNT(*) FROM dbo.tickets t JOIN dbo.customers c ON c.customer_id = t.customer_id
             WHERE CAST(t.created_at AS DATE) < c.onboarding_date)

    /* ---- agent assignments (half-open intervals) ---- */
    UNION ALL SELECT 'assignments with ended_at <= started_at',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments WHERE ended_at IS NOT NULL AND ended_at <= started_at)
    UNION ALL SELECT 'assignments starting before ticket creation',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments a JOIN dbo.tickets t ON t.ticket_id = a.ticket_id WHERE a.started_at < t.created_at)
    UNION ALL SELECT 'assignments starting before the agent hire date',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments a JOIN dbo.support_agents s ON s.agent_id = a.agent_id
             WHERE CAST(a.started_at AS DATE) < s.hire_date)
    UNION ALL SELECT 'overlapping assignment intervals on one ticket',
           (SELECT COUNT(*) FROM dbo.ticket_agent_assignments a
              JOIN dbo.ticket_agent_assignments b
                ON b.ticket_id = a.ticket_id AND b.assignment_id > a.assignment_id
               AND a.started_at < COALESCE(b.ended_at, @cutoff)
               AND b.started_at < COALESCE(a.ended_at, @cutoff))
)
SELECT check_name, violations, CASE WHEN violations = 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM checks
ORDER BY CASE WHEN violations = 0 THEN 1 ELSE 0 END, check_name;
GO

/* ------------------- Part C: informational profile (no PASS/FAIL) ------------------- */
SELECT 'first ticket created_at' AS metric, CONVERT(VARCHAR(19), MIN(created_at), 120) AS value FROM dbo.tickets UNION ALL
SELECT 'last ticket created_at',            CONVERT(VARCHAR(19), MAX(created_at), 120) FROM dbo.tickets UNION ALL
SELECT 'distinct customers with tickets',   CAST(COUNT(DISTINCT customer_id) AS VARCHAR(20)) FROM dbo.tickets UNION ALL
SELECT 'open-ended assignments (ended_at IS NULL)', CAST(COUNT(*) AS VARCHAR(20)) FROM dbo.ticket_agent_assignments WHERE ended_at IS NULL;
GO
