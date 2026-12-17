# Technical Support Operations: Advanced SQL Case Study

![SQL Server](https://img.shields.io/badge/SQL%20Server-2019%2B-CC2927)
![SQL](https://img.shields.io/badge/Language-SQL-blue)
![Questions](https://img.shields.io/badge/Business%20Questions-40-success)

SQL solutions to **40 business questions** about the operations of a technical-support department serving 200 corporate customers: ticket lifecycle, engineering effort and cost, customer stability over time, and agent workload.

The focus is **temporal analysis**: reconstructing what was true at a given moment (ticket status, owning agent, customer stability) from event logs, ownership intervals and sparse daily observations.

> All data is synthetic. Period: 2025-01-01 to 2025-06-30. Analytical cutoff: 2025-07-01 00:00:00 (exclusive), all timestamps in UTC.

---

## Business Questions Answered

- How long do tickets wait on customers, and what share of their lifetime does that take?
- Which workflow phases and work categories drive technical cost?
- Do escalations happen at unstable customers, and how many tickets follow a deterioration?
- Who owned a ticket at its first escalation, and how often do tickets change hands?
- What is the median time to first resolution for each ticket type?

## Data Model

![Entity relationship diagram](docs/erd.png)

| Table | Rows | Grain |
|---|---:|---|
| `customers` | 200 | One customer |
| `tickets` | 3,500 | One ticket |
| `ticket_details` | 3,272 | Optional metadata, 0 or 1 per ticket |
| `ticket_status_history` | 21,242 | One workflow status event |
| `ticket_breakdown` | 10,995 | One technical work event (effort and cost) |
| `stability_levels` | 5 | One stability label and rank |
| `customer_stability_observations` | 13,509 | One customer per observed date (sparse) |
| `support_agents` | 30 | One agent |
| `ticket_agent_assignments` | 3,899 | One ownership interval |

Full column definitions are in the [data dictionary](docs/data_dictionary.md).

## What the Solution Covers

| Level | Topic | Questions | Points | Main techniques |
|:---:|---|:---:|:---:|---|
| 1 | Joins and subqueries | Q01–Q09 | 14 | Outer joins, anti-joins, semi-joins, `CROSS JOIN` reporting grids |
| 2 | Ticket lifecycle | Q10–Q18 | 22 | `ROW_NUMBER`, `LAG`, `LEAD`, as-of lookups, interval building |
| 3 | Breakdown events | Q19–Q24 | 14 | `APPLY`, temporal joins, fan-out-safe aggregation |
| 4 | Customer stability | Q25–Q32 | 22 | Forward fill, change detection, gaps and islands, recursive CTE |
| 5 | Agent analytics and reporting | Q33–Q40 | 28 | Interval joins, running totals, `DENSE_RANK`, `PERCENTILE_CONT` |
| | **Total** | **40** | **100** | |

## Analytical Challenges and Rules

| Challenge | Rule applied |
|---|---|
| **Status at time T** | Latest status event with `status_at <= T` |
| **Agent at time T** | Half-open interval: `started_at <= T` and (`ended_at > T` or `ended_at IS NULL`) |
| **Stability at time T** | Latest observation on or before the date of T; future observations are never used |
| **Missing history** | Unknown stability stays `NULL` / `Unknown` and is never defaulted |
| **Repeated statuses** | A ticket can be escalated, resolved or reopened several times |
| **Open intervals** | The last status interval is measured to the cutoff and flagged as censored |
| **Row multiplication** | Aggregate each child table, or resolve one status per event, before joining |
| **Time boundaries** | Half-open ranges (`>= start AND < end`), no `BETWEEN` on timestamps |
| **Missing metadata** | Tickets without `ticket_details` are kept in ticket-level results |

## Repository Structure

```text
.
├── README.md
├── Student_Questions.xlsx          # 40 questions with output columns and grain
├── data/                           # 9 CSV files
├── docs/
│   ├── business_rules.md
│   ├── data_dictionary.md
│   ├── erd.mmd
│   └── erd.png
├── sql/
│   ├── 01_create_database.sql
│   ├── 02_create_tables.sql
│   ├── 03_constraints_indexes.sql
│   ├── 04_validation_queries.sql
│   ├── bulk_insert_examples.sql
│   ├── load_instructions.md
│   └── load_sqlserver.py
└── solutions/
    └── mohamed_hatem_answers.sql   # Solutions, labelled -- Q01 to -- Q40
```

## How to Run

**Requirements:** SQL Server 2019 or later and SSMS. The Python loader also needs Python 3.9+, `pyodbc` and ODBC Driver 17 or 18.

**Option A: Python loader** (creates the database and tables, loads the data, adds constraints and runs validation)

```bash
cd sql
pip install pyodbc
python load_sqlserver.py --server "localhost" --trust-server-certificate
```

**Option B: SSMS**

1. Run `01_create_database.sql`, then `02_create_tables.sql`.
2. Load the CSV files, parent tables first (see [load instructions](sql/load_instructions.md)).
3. Run `03_constraints_indexes.sql`, then `04_validation_queries.sql`. Every integrity check should show `PASS`.

Then open `solutions/mohamed_hatem_answers.sql` and run the queries one at a time.

## Skills Demonstrated

`SQL` · `Window Functions` · `CTEs` · `Temporal Joins` · `Gaps and Islands` · `Point-in-Time Analysis` · `Data Modeling` · `Business Rule Translation`

## Author

**Mohamed Hatem Waheed**, Data Analytics Engineer
