USE TechSupportOps;
GO

SELECT 'customers' AS TableName, COUNT(*) AS TotalRows
FROM dbo.customers

UNION ALL

SELECT 'stability_levels', COUNT(*)
FROM dbo.stability_levels

UNION ALL

SELECT 'support_agents', COUNT(*)
FROM dbo.support_agents

UNION ALL

SELECT 'tickets', COUNT(*)
FROM dbo.tickets

UNION ALL

SELECT 'ticket_details', COUNT(*)
FROM dbo.ticket_details

UNION ALL

SELECT 'ticket_status_history', COUNT(*)
FROM dbo.ticket_status_history

UNION ALL

SELECT 'ticket_breakdown', COUNT(*)
FROM dbo.ticket_breakdown

UNION ALL

SELECT 'customer_stability_observations', COUNT(*)
FROM dbo.customer_stability_observations

UNION ALL

SELECT 'ticket_agent_assignments', COUNT(*)
FROM dbo.ticket_agent_assignments;