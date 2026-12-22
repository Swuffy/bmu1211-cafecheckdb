# BMU1211 Database and Management – Term Project

## Cafe and Restaurant Online Check/Tab System (`CafeCheckDB`)

This folder contains the complete term project: the T-SQL script, the project report (DOCX and PDF) and the presentation (PPTX). All three deliverables use the placeholder team number **00**; replace it with your own two-digit team number before submission (see [Placeholders to replace](#placeholders-to-replace)).

---

## 1. Deliverables

| File | Description |
| --- | --- |
| `BMU1211_Takim00_Betik.sql` | Complete T-SQL script (7 parts, 1,608 lines). Creates `CafeCheckDB` from scratch, loads sample data, runs DML demos, 12 queries, views, indexes, procedures, function, triggers, security, transaction and backup/restore demos. |
| `BMU1211_Takim00_Rapor.pdf` | Project report, 86 pages, A4. Final submission format. |
| `BMU1211_Takim00_Rapor.docx` | Editable source of the report (same content, Word TOC field, live cross-references are plain text). |
| `BMU1211_Takim00_Sunum.pptx` | Presentation, 15 slides, 16:9. |
| `README.md` | This file. |
| `build\` | Generator scripts, source parts and QA helpers used to produce the deliverables (not part of the submission). |

For submission rename the three files with your team number, for example for team 7:

- `BMU1211_Takim07_Betik.sql`
- `BMU1211_Takim07_Rapor.pdf`
- `BMU1211_Takim07_Sunum.pptx`

---

## 2. Placeholders to replace

All personal data are fictional placeholders. Search the DOCX and PPTX for `[` or `00` and replace:

| Placeholder | Where |
| --- | --- |
| `Team 00 (Takım 00)` / `Team 00` / `Takım 00` | Report cover, declaration, TOC, footers; slide 1, slide footers; file names; script header comment |
| `[Student 1 Full Name]`, `[Student 2 Full Name]` | Report cover, declaration, Appendix B; slide 1 |
| `[Student Number]` | Report cover, declaration, Appendix B |
| `[Instructor Full Name]` | Report cover; slide 1 |
| `[Department / Programme]`, `[Faculty / University]` | Report cover; slide 1 |
| `[DD Month YYYY]`, `[DD.MM.YYYY]` | Report cover, declaration, Appendix B; slide 1 |
| Signature cells (empty) | Report declaration and Appendix B (sign after printing or insert an image) |

In the report also update **Table 1.3** (team members and task distribution) and the **contribution statement in Appendix B** if the names or the division of work differ.

The script header comment and the text of Appendix A contain the string `BMU1211_Takim00_Betik.sql`; if you rename the file, update the header comment in the script and, if you wish, the file name mentioned in Sections 1.5, 3.1 and Appendix A of the report.

---

## 3. Running the SQL script

### Requirements

- Microsoft SQL Server 2016 or newer (filtered indexes, `STRING_AGG`, `DROP ... IF EXISTS` are used). Tested on **SQL Server 2025 Express LocalDB (17.0)**.
- SQL Server Management Studio (SSMS) or `sqlcmd`.
- The login must be able to create/drop databases and read the instance backup folder (a local administrator / `sysadmin` login such as Windows authentication on LocalDB satisfies this).

### Option A – SSMS

1. Open `BMU1211_Takim00_Betik.sql` in SSMS (File > Open > File).
2. Make sure the query window is connected to your server with Windows Authentication (or a `sysadmin` login).
3. Press **F5** (Execute). The script runs top to bottom without user interaction.
4. At the end, `CafeCheckDB` is restored from its backup, set back to `MULTI_USER` and is ready to use. The Messages tab shows the results of the permission tests, the COMMIT/ROLLBACK demo and the backup/restore output.

> **Warning:** the script begins with `DROP DATABASE CafeCheckDB` if the database already exists. Do not run it on a server where you need an existing `CafeCheckDB`.

### Option B – sqlcmd

```bat
sqlcmd -S "(localdb)\MSSQLLocalDB" -E -f 65001 -b -I -i "BMU1211_Takim00_Betik.sql" -o "run_output.txt" -W -s "|"
```

- `-f 65001` is required because the script contains Turkish characters (ç, ğ, ı, ö, ş, ü).
- `-b` makes sqlcmd return a non-zero exit code on error; a successful run returns exit code 0.
- Replace `(localdb)\MSSQLLocalDB` with your instance name (for example `localhost\SQLEXPRESS` or `.`).

### What the script does

| Part | Content |
| --- | --- |
| 1 | Creates database `CafeCheckDB` and 7 tables: `CATEGORY`, `PRODUCT`, `WAITER`, `TABLE`, `CHECK`, `CHECK_DETAIL`, `PAYMENT` with named PK, FK, UNIQUE, CHECK and DEFAULT constraints. |
| 2 | Sample data relative to `GETDATE()`: 10 categories, 26 products (1 inactive), 10 waiters, 10 tables, 14 checks (11 closed, 3 open), 53 order lines, 13 payments (2 split payments). Also runs the initial `TABLE.Status` synchronisation (2.8). |
| 3.1 | Constraint tests T1–T9: each invalid row is rejected by the intended constraint (errors 547, 2627, 2601). |
| 3.2 | DML examples: INSERT / UPDATE / DELETE on `PRODUCT`, a rejected delete of a referenced product (FK error 547), a price update that leaves historical order lines unchanged, and a line deletion from an open check. |
| 4 | Queries Q1–Q12: best-selling products of the day, revenue by waiter, open tables, table status summary, product prices, inactive products, payment breakdown, top checks, category revenue, split payments, etc. (joins, LEFT JOIN, GROUP BY/HAVING, subqueries, string and date functions). |
| 5 | 4 views (`vw_TableStatus`, `vw_OpenTableSummary`, `vw_DailyProductSales`, `vw_WaiterRevenue`) and 5 nonclustered indexes including the filtered unique index `UX_CHECK_OneOpenPerTable`. |
| 6 | Scalar function `fn_GetCheckTotal`, triggers `TR_CHECK_SyncTableStatus`, `TR_CHECK_DETAIL_BlockClosed`, `TR_PAYMENT_ValidatePayment`, stored procedures `usp_OpenCheck`, `usp_AddItemToCheck`, `usp_CloseCheck` (with `TRY/CATCH`, `XACT_ABORT`, locking hints and user-defined error numbers 51xxx/52xxx/53xxx), followed by rolled-back demonstrations (6.8). |
| 7 | 7.1 roles `db_waiter`, `db_report`, `db_manager` and users `waiter_user`, `report_user`, `manager_user` (`WITHOUT LOGIN`) with `GRANT`/`DENY`; 7.2 permission tests with `EXECUTE AS USER ... REVERT`; 7.3 COMMIT transaction; 7.4 ROLLBACK transaction; 7.5 `BACKUP DATABASE` and `RESTORE DATABASE` with verification queries. |

### Notes on backup/restore

- The backup is written to the instance default backup folder (`SERVERPROPERTY('InstanceDefaultBackupPath')`); on LocalDB this is normally under `C:\Users\<user>\AppData\Local\Microsoft\Microsoft SQL Server Local DB\Instances\MSSQLLocalDB\`.
- If that value is empty, the script falls back to `C:\Users\Public\Documents\CafeCheckDB_Backup` and creates it with `xp_create_subdir`.
- `RESTORE DATABASE ... WITH REPLACE` switches the database to `SINGLE_USER` first and back to `MULTI_USER` afterwards. If the restore fails because another session is connected, close other query windows using `CafeCheckDB` and run the script again.
- The final state of the database after a complete run: 15 checks (the extra check 23 was created by the COMMIT demo), 14 payments, `Latte` price 90.00, check 13 without the deleted salad line, table 3 `Empty`.

---

## 4. Report and presentation

### Report structure (86 pages)

Cover (no page number) – Declaration of Academic Integrity – Abstract – Table of Contents – 1 Introduction – 2 Database Design – 3 Implementation – 4 Query Results and Discussion – 5 Conclusion – References – Appendix A (complete SQL script, verbatim) – Appendix B (rubric checklist, contribution statement, signatures) – Appendix C (presentation outline).

- Formatting: A4, 2.5 cm margins, Times New Roman 12 pt, 1.5 line spacing, justified, numbered headings with Word Heading styles, automatic TOC field, page numbers at the bottom centre (none on the cover).
- 44 figures and 26 tables, all numbered and referred to in the text.
- All result figures in Section 3 and 4 were captured from real executions of the script on SQL Server (no fabricated output).

### Presentation (15 slides)

1 Title – 2 Problem definition – 3 Scope and objectives – 4 Requirements and business rules – 5 E-R diagrams – 6 Relational schema and normalization – 7 Implementation overview – 8 Constraint tests and DML – 9 Views and indexes – 10 Function, triggers and procedures – 11 Query highlights (Q1, Q2) – 12 Security, transactions and backup/restore – 13 Interface concept – 14 Conclusion, limitations and future work – 15 References.

The slides use Segoe UI for body text and Consolas for SQL identifiers. If Segoe UI is not available on the presentation computer, PowerPoint substitutes a similar sans-serif font; check the slides once in that case.

### Regenerating the deliverables (optional)

Everything is generated from `D:\project\build\`. Required: Windows with Microsoft Word and PowerPoint, Python 3.14 with `python-docx`, `python-pptx`, `pillow`, `pymupdf`, `pyodbc`, `matplotlib`, and `sqlcmd`.

```powershell
cd D:\project\build
py -3 -X utf8 report.py                                    # -> BMU1211_Takim00_Rapor.docx
powershell -NoProfile -ExecutionPolicy Bypass -File .\make_pdf.ps1   # updates TOC, exports PDF
py -3 -X utf8 presentation.py                              # -> BMU1211_Takim00_Sunum.pptx
py -3 -X utf8 qa_report.py                                 # page count, free-space list, bookmarks
py -3 -X utf8 qa_text.py                                   # TOC/caption/leftover-markup checks
```

- The SQL script is assembled from `build\parts\*.sql` (see `build\patch_rename.py` for the recombine step). Appendix A of the report is extracted from the script by `build\sql_source.py`, so the listing always matches the `.sql` file.
- Result figures come from `build\capture.py` (runs the script through `pyodbc` and stores outputs in `build\out\captured.json`), `build\render.py`, `build\make_combined.py` and `build\diagrams.py`.
- The PDF and the slide PDF are exported through Word/PowerPoint COM; without Office, open the DOCX and PPTX manually and use Save As / Export > PDF. Remember to update the TOC field in Word (References > Update Table) after editing headings.

---

## 5. Rubric coverage (summary)

| Requirement | Where |
| --- | --- |
| >= 6 tables incl. M:N junction | 7 tables; `CHECK_DETAIL` resolves `CHECK`–`PRODUCT` (M:N) |
| >= 10 sample rows per table | 10 categories, 26 products, 10 waiters, 10 tables, 14 checks, 53 order lines, 13 payments |
| >= 10 queries, >= 4 multi-table joins, >= 1 LEFT JOIN | Q1–Q12 (Section 4.1) |
| >= 2 GROUP BY / HAVING | Q1, Q2, Q3, Q8, Q10, Q11 |
| >= 2 subqueries | Q4, Q7 (scalar subqueries in the `SELECT` list), Q8, Q9 (subqueries in `HAVING`) |
| >= 2 string / date functions | Date: `GETDATE`, `SYSDATETIME`, `CAST(... AS date)`, `DATEADD`, `DATEDIFF`, `FORMAT`; string: `LEN`, `LTRIM`, `RTRIM` (plus `COALESCE`, `CAST`, `CONCAT`-style `+` concatenation in queries, views and constraints) |
| INSERT / UPDATE / DELETE | Script section 3.2 (report Section 3.5) |
| >= 2 views, >= 1 index, >= 2 procedures, >= 1 UDF, >= 1 trigger | 4 views, 5 indexes, 3 procedures, 1 function, 3 triggers |
| Role + user, GRANT/DENY | 3 roles, 3 users, GRANT/DENY with tests (script 7.1–7.2, report Section 3.9.1) |
| BEGIN TRAN – COMMIT / ROLLBACK | Script 7.3–7.4 (report Section 3.9.2) |
| Backup + restore | Script 7.5 (report Section 3.9.3) |
| Script runs start-to-finish on an empty server | Verified with `sqlcmd`, exit code 0 |

The full mapping to the course rubric is **Table 4.2** of the report and **Table B.1** in Appendix B.

---

## 6. Web application (Flask + pyodbc)

A lightweight browser-based interface that connects to the same `CafeCheckDB` database. It is intentionally thin – every read goes through the project views and functions, and every write goes through the project stored procedures and triggers.

### Features

| Page | Route | What it does |
| --- | --- | --- |
| **Table Status (Dashboard)** | `/` | Live dining-room view from `vw_TableStatus` + `vw_OpenTableSummary`. KPIs: occupied/empty tables, open checks, today's revenue (closed checks only), outstanding balance. Click an **Empty** table → modal to open a check (`usp_OpenCheck`). Click an **Occupied** table → go to its check. |
| **Check detail** | `/checks/<id>` | Full check view: status badge, meta (table, waiter, guests, times), running/final bill via `fn_GetCheckTotal`, order lines table. If **Open**: *Remove* buttons per line, **Add item** panel (product dropdown grouped by category, live filter, quantity 1–100, calls `usp_AddItemToCheck`), **Close check** button (`usp_CloseCheck`). If **Closed**: payment panel (Cash / Card segmented control, default/max = remaining balance, inserts into `PAYMENT` with trigger validation), payment history. If **Cancelled**: read-only. |
| **Checks list** | `/checks` | All checks, newest first, filter tabs All / Open / Closed / Cancelled with counts. Columns: check link, table, waiter, guests, opened/closed, status badge, bill total, paid, balance (shows “X TL due” or “Paid” for closed checks). |
| **Reports** | `/reports` | Live execution of the analytical queries (Q1, Q2, Q7, Q10, Q11) plus KPIs and open-checks table. CSS bar charts for product sales, waiter share, payment method split, category revenue, and 7-day trend (today highlighted). |
| **Health** | `/healthz` | JSON `{status:"ok", DatabaseName, ServerName, Checks, Tables}` or `503` with error. |

### Screenshots

| Dashboard | Open check dialog | Open check detail |
| --- | --- | --- |
| ![Dashboard](docs/screenshots/01-dashboard.png) | ![Open check dialog](docs/screenshots/02-open-check-dialog.png) | ![Check open](docs/screenshots/03-check-open.png) |

| Closed & paid check | Checks list | Reports |
| --- | --- | --- |
| ![Check closed](docs/screenshots/04-check-closed-paid.png) | ![Checks](docs/screenshots/05-checks.png) | ![Reports](docs/screenshots/06-reports.png) |

### Requirements

- Python 3.10+ (tested on 3.13/3.14)
- Microsoft ODBC Driver 17 or 18 for SQL Server (the app auto-picks the best installed driver)
- Access to the SQL Server instance where `CafeCheckDB` exists (default: LocalDB `(localdb)\MSSQLLocalDB`)
- `pip install -r requirements.txt` (installs `Flask>=3.0`, `pyodbc>=5.0`)

### Run

```bat
cd D:\project
pip install -r requirements.txt
python app\app.py
```

Then open **http://127.0.0.1:5000/** in your browser.

CLI connection check (no server start):

```bat
python app\app.py --check
```

### Configuration (environment variables)

| Variable | Default | Purpose |
| --- | --- | --- |
| `CAFECHECK_CONN` | *(built from parts below)* | Full ODBC connection string; if set, the others are ignored. |
| `CAFECHECK_DRIVER` | Auto-detected (prefers ODBC Driver 18/17) | ODBC driver name exactly as listed by `pyodbc.drivers()`. |
| `CAFECHECK_SERVER` | `(localdb)\MSSQLLocalDB` | SQL Server instance. |
| `CAFECHECK_DB` | `CafeCheckDB` | Database name. |
| `HOST` | `127.0.0.1` | Bind address for the dev server. |
| `PORT` | `5000` | Port for the dev server. |
| `CAFECHECK_SECRET` | `cafecheckdb-local-development-key` | Flask session secret. |

Example for a named instance with SQL authentication:

```bat
set CAFECHECK_CONN=DRIVER={ODBC Driver 18 for SQL Server};SERVER=localhost\SQLEXPRESS;DATABASE=CafeCheckDB;UID=app_user;PWD=secret;TrustServerCertificate=yes;APP=CafeCheckDB Web;
python app\app.py
```

### Demo flow (with the canonical database state after running `BMU1211_Takim00_Betik.sql`)

1. Dashboard shows 7 Empty / 3 Occupied tables (Tables 2, 5, 9 occupied by checks 12, 13, 14). Today's revenue 4,350.00 TL (7 closed checks).
2. Click **Table 1 (Empty)** → dialog → choose **Mehmet Aydın**, 3 guests → *Open check* → redirected to new check (e.g. #25), table 1 now Occupied with running bill 0.00.
3. *Add item*: filter “çay”, pick **Çay**, qty 3 → *Add to check* (calls `usp_AddItemToCheck`, accumulates qty, price snapshot 15.00). Add **Latte** qty 1 (90.00). Running bill 135.00.
4. *Close check* → bill fixed at 135.00, table 1 back to Empty.
5. *Payment*: Cash 40.00 → *Record payment* (remaining 95.00). Card 95.00 → paid in full, two payments recorded.
6. Reports: Q1 shows **Çay** at top (qty reflects today's closed checks); Q2 **Elif Demir** 1,450.00 TL (top waiter); Q7 Card ~74% / Cash ~26%; Q10 **Ana Yemekler** 2,130.00 TL; Q11 7-day bar chart with today 4,350.00 TL.
7. Error cases are handled by the database triggers and shown as friendly toasts: try opening a check on an occupied table, adding an inactive product (Mevsim Meyveli Pasta, ID 26), removing a line from a closed check, over-paying, or closing an empty check.

### Repository layout (relevant files)

```
D:\project\
├─ app/
│  ├─ app.py                 # Flask application (all routes, DB access, template filters)
│  ├─ templates/
│  │  ├─ base.html           # Layout, top bar, flash toasts, footer
│  │  ├─ dashboard.html      # Table status, KPIs, open-checks list, flow diagram, modal
│  │  ├─ check.html          # Check detail, order lines, add-item panel, payment panel
│  │  ├─ checks.html         # Checks list with filter tabs
│  │  ├─ reports.html        # KPI row, Q1/Q2/Q7/Q10/Q11 cards + charts, open tables
│  │  └─ error.html          # 404 / 500 pages with DB hint
│  └─ static/
│     ├─ css/style.css       # Modern palette (navy/blue/amber, green=Empty, red=Occupied)
│     └─ js/app.js           # Dialog open/close, product filter, Enter shortcut, toast dismiss
├─ BMU1211_Takim00_Betik.sql # Source-of-truth T-SQL script (UTF-8 BOM, CRLF)
├─ BMU1211_Takim00_Rapor.docx / .pdf
├─ BMU1211_Takim00_Sunum.pptx
├─ requirements.txt          # Flask, pyodbc
├─ .gitignore                # build/, __pycache__/, *.bak, .venv/, etc.
├─ .gitattributes            # text=auto, binary for pdf/docx/pptx, CRLF for *.sql/*.ps1
└─ docs/screenshots/         # App screenshots for this README
```

> **Note:** the `build/` directory contains generator scripts and QA helpers used to create the deliverables. It is git-ignored and not required to run the web app.
