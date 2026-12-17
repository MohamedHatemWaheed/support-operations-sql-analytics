#!/usr/bin/env python3
"""
Load the Technical Support SQL case-study data into Microsoft SQL Server (2019+) with pyodbc.

Steps performed (each can be skipped):
  1. run 01_create_database.sql        (connects to 'master')
  2. run 02_create_tables.sql
  3. load the 9 CSV files, PARENT TABLES FIRST
  4. run 03_constraints_indexes.sql    (foreign keys / checks / indexes, after the load)
  5. run 04_validation_queries.sql     (prints the row-count and integrity check results)

No credentials are stored in this file. Connection settings come from command-line options or
environment variables (command-line wins):

  --server   / SQL_SERVER     default: localhost         (examples: .\\SQLEXPRESS, localhost,1433)
  --database / SQL_DATABASE   default: TechSupportOps
  --driver   / SQL_DRIVER     default: ODBC Driver 18 for SQL Server  (17 also works)
  --user     / SQL_USER       if omitted -> Windows / integrated authentication (Trusted_Connection=yes)
  password   / SQL_PASSWORD   only used with --user; if missing you are prompted (never put it on the command line)
  --trust-server-certificate  adds TrustServerCertificate=yes (typical for a local developer instance)

Examples
  python load_sqlserver.py --server ".\\SQLEXPRESS" --trust-server-certificate
  python load_sqlserver.py --server myhost --user sa --trust-server-certificate
  python load_sqlserver.py --dry-run            # only parses/converts the CSV files, no connection needed

STATUS: written for pyodbc and standard T-SQL, but NOT executed against a real SQL Server by the author
(no instance was available). If you hit a problem, try --no-fast-executemany first.
"""
from __future__ import annotations

import argparse
import csv
import getpass
import os
import re
import sys
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path

# Parent tables first, children afterwards.
LOAD_ORDER = [
    "customers",
    "stability_levels",
    "support_agents",
    "tickets",
    "ticket_details",
    "ticket_status_history",
    "ticket_breakdown",
    "customer_stability_observations",
    "ticket_agent_assignments",
]

# column -> converter kind. i=int, s=str, ts=datetime, d=date, dec=Decimal  (empty string -> NULL)
COLUMNS = {
    "customers": [("customer_id", "i"), ("customer_name", "s"), ("customer_segment", "s"), ("region", "s"), ("onboarding_date", "d")],
    "stability_levels": [("stability_status", "s"), ("stability_rank", "i")],
    "support_agents": [("agent_id", "i"), ("agent_name", "s"), ("team", "s"), ("region", "s"), ("hire_date", "d")],
    "tickets": [("ticket_id", "i"), ("customer_id", "i"), ("created_at", "ts"), ("priority", "s"), ("channel", "s")],
    "ticket_details": [("ticket_id", "i"), ("ticket_name", "s"), ("ticket_type", "s"), ("severity", "s"), ("description", "s")],
    "ticket_status_history": [("status_event_id", "i"), ("ticket_id", "i"), ("status", "s"), ("status_at", "ts"),
                              ("changed_by_agent_id", "i"), ("status_reason", "s")],
    "ticket_breakdown": [("breakdown_id", "i"), ("ticket_id", "i"), ("occurred_at", "ts"), ("breakdown_category", "s"),
                         ("component_name", "s"), ("effort_minutes", "i"), ("cost_egp", "dec"), ("breakdown_description", "s")],
    "customer_stability_observations": [("customer_id", "i"), ("snapshot_date", "d"), ("stability_status", "s")],
    "ticket_agent_assignments": [("assignment_id", "i"), ("ticket_id", "i"), ("agent_id", "i"), ("started_at", "ts"), ("ended_at", "ts")],
}

GO_RE = re.compile(r"^\s*GO\s*(?:--.*)?$", re.IGNORECASE | re.MULTILINE)


def convert(value: str, kind: str):
    if value == "":
        return None
    if kind == "i":
        return int(value)
    if kind == "dec":
        return Decimal(value)
    if kind == "ts":
        return datetime.strptime(value, "%Y-%m-%d %H:%M:%S")
    if kind == "d":
        return datetime.strptime(value, "%Y-%m-%d").date()
    return value


def read_csv_rows(path: Path, table: str):
    spec = COLUMNS[table]
    with path.open("r", encoding="utf-8-sig", newline="") as fh:
        reader = csv.reader(fh)
        header = next(reader)
        expected = [c for c, _ in spec]
        if header != expected:
            raise SystemExit(f"{path.name}: header {header} does not match expected {expected}")
        rows = []
        for n, rec in enumerate(reader, start=2):
            if len(rec) != len(spec):
                raise SystemExit(f"{path.name} line {n}: expected {len(spec)} fields, found {len(rec)}")
            try:
                rows.append(tuple(convert(v, k) for v, (_, k) in zip(rec, spec)))
            except ValueError as exc:
                raise SystemExit(f"{path.name} line {n}: {exc}") from exc
    return rows


def split_batches(sql_text: str):
    """Split a script on GO separator lines (GO is an SSMS/sqlcmd command, not T-SQL)."""
    return [b.strip() for b in GO_RE.split(sql_text) if b.strip()]


def find_dirs(args):
    here = Path(__file__).resolve().parent
    data = Path(args.data_dir) if args.data_dir else next(
        (p for p in (here / "data", here.parent / "data", here.parent / "student" / "data") if p.is_dir()), None)
    sqld = Path(args.sql_dir) if args.sql_dir else next(
        (p for p in (here, here.parent / "sql", here.parent / "student" / "sql") if (p / "02_create_tables.sql").exists()), None)
    if data is None or not data.is_dir():
        raise SystemExit("Cannot find the data folder; pass --data-dir")
    if sqld is None:
        raise SystemExit("Cannot find the SQL scripts folder; pass --sql-dir")
    return data, sqld


def connection_string(args, database: str) -> str:
    parts = [f"DRIVER={{{args.driver}}}", f"SERVER={args.server}", f"DATABASE={database}"]
    if args.user:
        pwd = os.environ.get("SQL_PASSWORD") or getpass.getpass(f"Password for {args.user}: ")
        parts += [f"UID={args.user}", f"PWD={pwd}"]
    else:
        parts.append("Trusted_Connection=yes")
    if args.trust_server_certificate:
        parts.append("TrustServerCertificate=yes")
    return ";".join(parts) + ";"


def run_script(conn, path: Path, show_results: bool = False):
    print(f"-- running {path.name}")
    cur = conn.cursor()
    for batch in split_batches(path.read_text(encoding="utf-8")):
        if re.match(r"^\s*USE\s+\w+\s*;?\s*$", batch, re.IGNORECASE):
            continue  # the connection already targets the right database
        cur.execute(batch)
        while True:
            if show_results and cur.description:
                cols = [c[0] for c in cur.description]
                rows = cur.fetchall()
                print("   " + " | ".join(cols))
                for r in rows:
                    print("   " + " | ".join("" if v is None else str(v) for v in r))
            if not cur.nextset():
                break
    cur.close()


def load_table(conn, table: str, rows, fast: bool, chunk: int = 5000):
    cols = [c for c, _ in COLUMNS[table]]
    sql = f"INSERT INTO dbo.{table} ({', '.join(cols)}) VALUES ({', '.join('?' for _ in cols)})"
    cur = conn.cursor()
    cur.fast_executemany = fast
    for i in range(0, len(rows), chunk):
        cur.executemany(sql, rows[i:i + chunk])
    conn.commit()
    cur.close()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--server", default=os.environ.get("SQL_SERVER", "localhost"))
    ap.add_argument("--database", default=os.environ.get("SQL_DATABASE", "TechSupportOps"))
    ap.add_argument("--driver", default=os.environ.get("SQL_DRIVER", "ODBC Driver 18 for SQL Server"))
    ap.add_argument("--user", default=os.environ.get("SQL_USER"))
    ap.add_argument("--trust-server-certificate", action="store_true")
    ap.add_argument("--data-dir")
    ap.add_argument("--sql-dir")
    ap.add_argument("--skip-create-db", action="store_true", help="do not run 01_create_database.sql")
    ap.add_argument("--skip-create-tables", action="store_true", help="do not run 02_create_tables.sql (tables must exist and be empty)")
    ap.add_argument("--skip-constraints", action="store_true", help="do not run 03_constraints_indexes.sql")
    ap.add_argument("--skip-validation", action="store_true", help="do not run 04_validation_queries.sql")
    ap.add_argument("--no-fast-executemany", action="store_true")
    ap.add_argument("--dry-run", action="store_true", help="parse and convert all CSV files only; no database connection")
    args = ap.parse_args(argv)

    data_dir, sql_dir = find_dirs(args)
    print(f"data folder: {data_dir}\nsql folder:  {sql_dir}")

    tables = {}
    for t in LOAD_ORDER:
        tables[t] = read_csv_rows(data_dir / f"{t}.csv", t)
        print(f"   parsed {t:<34}{len(tables[t]):>8,} rows")
    if args.dry_run:
        print("Dry run finished: every CSV parsed and converted. No database was touched.")
        return 0

    try:
        import pyodbc  # imported late so --dry-run works without it
    except ImportError:
        raise SystemExit("pyodbc is not installed: pip install pyodbc  (and install the Microsoft ODBC Driver 17/18)")

    if not args.skip_create_db:
        with pyodbc.connect(connection_string(args, "master"), autocommit=True) as master:
            run_script(master, sql_dir / "01_create_database.sql")

    with pyodbc.connect(connection_string(args, args.database), autocommit=False) as conn:
        if not args.skip_create_tables:
            conn.autocommit = True
            run_script(conn, sql_dir / "02_create_tables.sql")
            conn.autocommit = False
        for t in LOAD_ORDER:
            load_table(conn, t, tables[t], fast=not args.no_fast_executemany)
            print(f"   loaded {t:<34}{len(tables[t]):>8,} rows")
        conn.autocommit = True
        if not args.skip_constraints:
            run_script(conn, sql_dir / "03_constraints_indexes.sql")
        if not args.skip_validation:
            run_script(conn, sql_dir / "04_validation_queries.sql", show_results=True)
    print("Done.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
