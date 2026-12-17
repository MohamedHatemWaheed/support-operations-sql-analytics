# Loading the data into SQL Server (Windows)

This guide targets **Microsoft SQL Server 2019 or later** on Windows. Installer screens and download pages change from
time to time - if a step below no longer matches what you see, check the current Microsoft documentation.

## 1. What you need
1. **SQL Server** (Developer or Express edition is enough; 2019, 2022 or later) - install the *Database Engine*.
2. **SQL Server Management Studio (SSMS)** - to run the scripts and queries.
3. Only for the Python loader: **Python 3.9+**, the **Microsoft ODBC Driver 17 or 18 for SQL Server**, and `pip install pyodbc`.

## 2. Create the database and tables
In SSMS connect to your instance (for a local default install the server name is usually `localhost`; for Express it is often
`.\SQLEXPRESS`), open each file with *File > Open > File* and press **Execute (F5)**:
1. `sql/01_create_database.sql` - creates the database `TechSupportOps` (safe to run again).
2. `sql/02_create_tables.sql` - creates the nine tables (drops and recreates them if they exist).

## 3. Load the CSV files - choose ONE method
Load order matters if foreign keys already exist; the scripts add them **after** loading, so any order works, but the safe
parents-first order is: `customers`, `stability_levels`, `support_agents`, `tickets`, `ticket_details`, `ticket_status_history`,
`ticket_breakdown`, `customer_stability_observations`, `ticket_agent_assignments`.

### Method A - Python loader (recommended; does steps 2-5 for you)
```
cd sql
pip install pyodbc
python load_sqlserver.py --server "localhost" --trust-server-certificate
```
- Windows authentication is used unless you pass `--user NAME` (the password is then read from the `SQL_PASSWORD`
  environment variable or asked interactively - it is never stored in the script).
- Other options: `--database`, `--driver "ODBC Driver 17 for SQL Server"`, `--data-dir`, `--skip-create-db`, `--dry-run`
  (parse the CSV files only), `--no-fast-executemany` (use this if the driver complains about parameter types).
- Environment variables `SQL_SERVER`, `SQL_DATABASE`, `SQL_DRIVER`, `SQL_USER`, `SQL_PASSWORD` can replace the options.

### Method B - BULK INSERT
1. Copy the `data` folder to a local path that the **SQL Server service account** can read (for example `C:\TechSupportData\`).
   A file in your Downloads or Desktop folder is often not readable by the service.
2. Open `sql/bulk_insert_examples.sql`, edit `@folder`, execute it.
3. `FORMAT = 'CSV'` requires SQL Server 2017+. The files are UTF-8, so the script uses `CODEPAGE = '65001'`.

### Method C - SSMS "Import Flat File" wizard
Right-click the database > *Tasks* > *Import Flat File...*. Because the wizard guesses column types, **load into the tables
created by `02_create_tables.sql`** using *Tasks > Import Data...* (flat-file source, existing table as destination) and check the
column mappings (dates must go to `DATE`, timestamps to `DATETIME2(0)`). Empty fields must become NULL, not empty strings.

## 4. Add constraints and indexes
Execute `sql/03_constraints_indexes.sql`. If a foreign key fails, a table was loaded incompletely - reload it.

## 5. Verify
Execute `sql/04_validation_queries.sql`. Part A compares row counts, part B must show **PASS** on every line.

## 6. Troubleshooting
| Symptom | Likely cause |
|---|---|
| `Cannot bulk load because the file ... could not be opened` | Path not readable by the SQL Server service account, or the path is on your machine while the server is remote |
| Strange characters in names | File read with the wrong code page - use `CODEPAGE = '65001'` / UTF-8 |
| `Conversion failed when converting date and/or time` | Wrong column type; recreate the tables with `02_create_tables.sql` |
| pyodbc: `Data source name not found` | Wrong `--driver` name; list installed drivers with `python -c "import pyodbc; print(pyodbc.drivers())"` |
| pyodbc: certificate error | Add `--trust-server-certificate` for a local developer instance |
| `Violation of PRIMARY KEY` | The table was loaded twice - rerun `02_create_tables.sql` and load again |
