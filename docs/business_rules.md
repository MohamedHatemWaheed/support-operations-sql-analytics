# Business Rules and Conventions

These rules define how time, status, stability and ownership must be interpreted in every question. Rules A-J are referenced by the question statements.

## Time zone, types and cutoff

All timestamps are UTC, stored as DATETIME2(0) and written YYYY-MM-DD HH:MM:SS. Dates are DATE. Money is DECIMAL(12,2) in EGP. The reference period is 2025-01-01 to 2025-06-30; the analytical cutoff is 2025-07-01 00:00:00 (exclusive). No record lies at or after the cutoff.

## A. Status at time T

The status of a ticket at time T is the latest status event of that ticket with status_at <= T. Ties (which do not occur within one ticket) are broken by the higher status_event_id. An event whose timestamp equals T is already effective.

## B. Stability at time T

The stability of a customer at time T is the latest observation of that customer with snapshot_date <= the DATE part of T. Observations become effective at 00:00:00 UTC on their snapshot_date and stay effective until the next observation date. If no such observation exists the stability is UNKNOWN (NULL). Future observations are never used.

## C. Agent at time T

The owning agent at time T is the assignment interval with started_at <= T AND (ended_at > T OR ended_at IS NULL). Intervals are half-open [started_at, ended_at). NULL ended_at means the assignment is still active at the cutoff. A ticket never has two active primary owners; short ownership gaps (no active owner) exist.

## D. Status duration

A status interval is [status_at, next_status_at) where the next event is the following event of the same ticket (LEAD). For the final interval the observed elapsed time is measured up to the cutoff; such durations are cutoff-censored and must be labelled.

## E. Repeated statuses

A ticket can visit the same status many times (e.g. In Progress, Pending Customer, Escalated, Resolved). Never assume one visit per status.

## F. Stability changes

Repeated observations with the same stability status are not new change points. The first observation of a customer is not a change. A status that returns later starts a new run.

## G. NULL and missing values

Unknown historical stability must stay NULL / 'Unknown'; never default it to 'very stable'. Tickets without ticket_details have NULL name/type.

## H. Aggregation grain

Joining several one-to-many tables multiplies rows (fan-out). Aggregate each child to the required grain before joining, or resolve one status/agent per fact row before aggregating.

## I. First vs. latest resolution

A ticket can be Resolved several times (reopened tickets). 'First resolution' is the earliest Resolved event; 'most recent resolution' is the latest.

## J. Time boundaries

Use half-open ranges (>= start AND < end) for periods and intervals. Avoid BETWEEN on timestamps.

## Stability rank

stability_levels: very stable=1, stable=2, natural=3, unstable=4, very unstable=5. A higher rank means worse stability. The label 'natural' is intentional.

## Ticket workflow status vs. customer stability

Ticket workflow status is the lifecycle phase of ONE ticket. Customer stability is the operational condition of the CUSTOMER over time. They are independent temporal concepts: a breakdown event happens during a particular ticket status while the customer has its own stability status at the same timestamp.

## Global answer conventions

Cutoff = 2025-07-01 00:00:00 (exclusive). All timestamps are UTC. Use half-open ranges [start, end). Status/stability/agent 'at time T' follow the Business_Rules sheet. Table 'dbo.' prefix is assumed. Unless a question says otherwise, sort the output by the leading key columns; row order is not graded.
