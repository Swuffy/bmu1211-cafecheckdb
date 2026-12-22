# -*- coding: utf-8 -*-
"""
CafeCheckDB - Cafe and Restaurant Online Check/Tab System
Web interface for the BMU1211 Database and Management term project.

The application is a thin presentation layer over the CafeCheckDB database:

* reads go through the project views and functions
  (vw_TableStatus, vw_OpenTableSummary, vw_WaiterRevenue, fn_GetCheckTotal, ...)
* every write goes through the project stored procedures and triggers
  (usp_OpenCheck, usp_AddItemToCheck, usp_CloseCheck, TR_PAYMENT_ValidatePayment,
  TR_CHECK_DETAIL_BlockClosed, TR_CHECK_SyncTableStatus)
* colours (green = Empty, red = Occupied) exist only in this interface layer;
  the database stores the text 'Empty' or 'Occupied' in TABLE.Status.

Run:  python app/app.py     ->  http://127.0.0.1:5000
"""
import datetime as dt
import os
import re
import sys
from decimal import Decimal, InvalidOperation

import pyodbc
from flask import (Flask, abort, flash, g, jsonify, redirect, render_template,
                   request, url_for)

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

app = Flask(__name__)
app.secret_key = os.environ.get("CAFECHECK_SECRET", "cafecheckdb-local-development-key")

DB_HINT = ("Make sure SQL Server is running, that the CafeCheckDB database exists "
           "(run BMU1211_Takim00_Betik.sql once) and that CAFECHECK_SERVER or "
           "CAFECHECK_CONN points to the right instance.")


# ---------------------------------------------------------------------------
# Database connection
# ---------------------------------------------------------------------------
def _pick_driver():
    """Choose the best installed ODBC driver for SQL Server."""
    drivers = pyodbc.drivers()
    for wanted in ("ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server",
                   "ODBC Driver 13 for SQL Server", "SQL Server Native Client 11.0"):
        if wanted in drivers:
            return wanted
    for name in drivers:
        if "SQL Server" in name:
            return name
    return "ODBC Driver 17 for SQL Server"


def connection_string():
    """Build the ODBC connection string (overridable with CAFECHECK_CONN)."""
    if os.environ.get("CAFECHECK_CONN"):
        return os.environ["CAFECHECK_CONN"]
    driver = os.environ.get("CAFECHECK_DRIVER") or _pick_driver()
    server = os.environ.get("CAFECHECK_SERVER", r"(localdb)\MSSQLLocalDB")
    database = os.environ.get("CAFECHECK_DB", "CafeCheckDB")
    return ("DRIVER={%s};SERVER=%s;DATABASE=%s;Trusted_Connection=yes;"
            "TrustServerCertificate=yes;APP=CafeCheckDB Web;" % (driver, server, database))


def db():
    """One connection per request (autocommit: procedures manage their own transactions)."""
    if "db" not in g:
        g.db = pyodbc.connect(connection_string(), autocommit=True, timeout=8)
    return g.db


@app.teardown_appcontext
def close_db(_exc):
    con = g.pop("db", None)
    if con is not None:
        try:
            con.close()
        except pyodbc.Error:
            pass


def query(sql, params=()):
    cur = db().cursor()
    cur.execute(sql, params)
    cols = [d[0] for d in cur.description]
    rows = [dict(zip(cols, row)) for row in cur.fetchall()]
    cur.close()
    return rows


def scalar(sql, params=()):
    cur = db().cursor()
    cur.execute(sql, params)
    row = cur.fetchone()
    cur.close()
    return row[0] if row is not None else None


def execute(sql, params=()):
    cur = db().cursor()
    cur.execute(sql, params)
    cur.close()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def friendly_error(exc):
    """Extract the readable SQL Server / ODBC error text for the user."""
    msg = str(exc)
    m = re.search(r"\[SQL Server\]\s*(.+?)(?:\s*\(\d+\)\s*\(SQL|\s*\(SQL|$)", msg, re.S)
    if m:
        return m.group(1).strip().rstrip(".")
    m = re.search(r"\[Microsoft\]\[[^\]]+\]\s*(.+?)(?:\s*\(\d+\)|$)", msg, re.S)
    if m:
        return m.group(1).strip()
    return msg.strip()[:300]


def to_int(value, default=None):
    try:
        return int(str(value).strip())
    except (TypeError, ValueError):
        return default


def to_decimal(value, default=None):
    try:
        return Decimal(str(value).replace(",", ".").strip())
    except (InvalidOperation, TypeError, ValueError):
        return default


@app.template_filter("money")
def money(value):
    try:
        return "{:,.2f}".format(Decimal(str(value or 0)))
    except (InvalidOperation, ValueError):
        return "0.00"


@app.template_filter("dt")
def fmt_dt(value):
    return value.strftime("%d.%m.%Y %H:%M") if value else "—"


@app.template_filter("time")
def fmt_time(value):
    return value.strftime("%H:%M") if value else "—"


@app.template_filter("date")
def fmt_date(value):
    return value.strftime("%d.%m.%Y") if value else "—"


@app.context_processor
def inject_globals():
    return {"now": dt.datetime.now().strftime("%d.%m.%Y · %H:%M")}


# ---------------------------------------------------------------------------
# Dashboard: table status
# ---------------------------------------------------------------------------
@app.route("/")
def dashboard():
    tables = query("""
        SELECT TS.TableID, TS.TableNumber, TS.Capacity, TS.Location, TS.Status,
               TS.OpenCheckID, TS.WaiterID, TS.GuestCount, TS.OpenTime,
               W.FirstName + N' ' + W.LastName AS WaiterName,
               OS.ItemLines, OS.TotalItems, OS.RunningTotal, OS.MinutesOpen
        FROM dbo.vw_TableStatus AS TS
        LEFT JOIN dbo.WAITER AS W ON W.WaiterID = TS.WaiterID
        LEFT JOIN dbo.vw_OpenTableSummary AS OS ON OS.CheckID = TS.OpenCheckID
        ORDER BY TS.TableNumber;
    """)
    waiters = query("""
        SELECT WaiterID, FirstName + N' ' + LastName AS WaiterName
        FROM dbo.WAITER
        WHERE IsActive = 1
        ORDER BY FirstName, LastName;
    """)
    open_checks = query("SELECT * FROM dbo.vw_OpenTableSummary ORDER BY TableNumber;")
    stats = query("""
        SELECT
            (SELECT COUNT(*) FROM dbo.[TABLE]) AS TotalTables,
            (SELECT COUNT(*) FROM dbo.[TABLE] WHERE Status = N'Occupied') AS Occupied,
            (SELECT COUNT(*) FROM dbo.[TABLE] WHERE Status = N'Empty') AS Empty,
            (SELECT COUNT(*) FROM dbo.[CHECK] WHERE Status = N'Open') AS OpenChecks,
            (SELECT COUNT(*) FROM dbo.[CHECK]
              WHERE Status = N'Closed'
                AND CAST(CloseTime AS date) = CAST(GETDATE() AS date)) AS TodayChecks,
            (SELECT CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2))
               FROM dbo.[CHECK] AS C
               JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
              WHERE C.Status = N'Closed'
                AND CAST(C.CloseTime AS date) = CAST(GETDATE() AS date)) AS TodayRevenue,
            (SELECT CAST(COALESCE(SUM(X.Total - X.Paid), 0) AS decimal(12, 2))
               FROM (SELECT C.CheckID,
                            dbo.fn_GetCheckTotal(C.CheckID) AS Total,
                            COALESCE((SELECT SUM(P.Amount) FROM dbo.PAYMENT AS P
                                       WHERE P.CheckID = C.CheckID), 0) AS Paid
                       FROM dbo.[CHECK] AS C
                      WHERE C.Status = N'Closed') AS X
              WHERE X.Total > X.Paid) AS Outstanding
    """)[0]
    return render_template("dashboard.html", tables=tables, waiters=waiters,
                           open_checks=open_checks, stats=stats)


@app.route("/tables/<int:table_id>/open", methods=["POST"])
def open_check(table_id):
    waiter_id = to_int(request.form.get("waiter_id"))
    guest_count = to_int(request.form.get("guest_count"), 2)
    if waiter_id is None:
        flash("Please choose the waiter who opens the check.", "error")
        return redirect(url_for("dashboard"))
    if guest_count is None or not (1 <= guest_count <= 30):
        flash("Guest count must be between 1 and 30.", "error")
        return redirect(url_for("dashboard"))
    try:
        cur = db().cursor()
        cur.execute(
            "DECLARE @id int; "
            "EXEC dbo.usp_OpenCheck @TableID = ?, @WaiterID = ?, @GuestCount = ?, @CheckID = @id OUTPUT; "
            "SELECT @id AS CheckID;",
            (table_id, waiter_id, guest_count))
        new_id = cur.fetchone()[0]
        cur.close()
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("dashboard"))
    flash(f"Check #{new_id} opened. The table is now Occupied.", "success")
    return redirect(url_for("check_detail", check_id=new_id))


# ---------------------------------------------------------------------------
# Checks: list and detail
# ---------------------------------------------------------------------------
@app.route("/checks")
def checks():
    status = request.args.get("status", "All")
    if status not in ("All", "Open", "Closed", "Cancelled"):
        status = "All"
    rows = query("""
        SELECT C.CheckID, C.TableID, T.TableNumber, T.Location, C.WaiterID,
               W.FirstName + N' ' + W.LastName AS WaiterName,
               C.GuestCount, C.OpenTime, C.CloseTime, C.Status,
               dbo.fn_GetCheckTotal(C.CheckID) AS BillTotal,
               COALESCE((SELECT SUM(P.Amount) FROM dbo.PAYMENT AS P
                          WHERE P.CheckID = C.CheckID), 0) AS PaidTotal
        FROM dbo.[CHECK] AS C
        JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
        JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
        WHERE (? = N'All' OR C.Status = ?)
        ORDER BY C.CheckID DESC;
    """, (status, status))
    counts = {"All": 0, "Open": 0, "Closed": 0, "Cancelled": 0}
    for row in query("SELECT Status, COUNT(*) AS Cnt FROM dbo.[CHECK] GROUP BY Status;"):
        counts[row["Status"]] = row["Cnt"]
        counts["All"] += row["Cnt"]
    return render_template("checks.html", checks=rows, status=status, counts=counts)


@app.route("/checks/<int:check_id>")
def check_detail(check_id):
    rows = query("""
        SELECT C.CheckID, C.TableID, T.TableNumber, T.Capacity, T.Location,
               C.WaiterID, W.FirstName + N' ' + W.LastName AS WaiterName,
               C.GuestCount, C.OpenTime, C.CloseTime, C.Status,
               DATEDIFF(MINUTE, C.OpenTime, COALESCE(C.CloseTime, SYSDATETIME())) AS Minutes,
               dbo.fn_GetCheckTotal(C.CheckID) AS BillTotal
        FROM dbo.[CHECK] AS C
        JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
        JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
        WHERE C.CheckID = ?;
    """, (check_id,))
    if not rows:
        abort(404)
    check = rows[0]

    lines = query("""
        SELECT D.ProductID, P.ProductName, CAT.CategoryName, D.Quantity, D.UnitPrice,
               CAST(D.Quantity * D.UnitPrice AS decimal(12, 2)) AS LineTotal,
               D.AddedAt, D.Note
        FROM dbo.CHECK_DETAIL AS D
        JOIN dbo.PRODUCT AS P ON P.ProductID = D.ProductID
        JOIN dbo.CATEGORY AS CAT ON CAT.CategoryID = P.CategoryID
        WHERE D.CheckID = ?
        ORDER BY CAT.CategoryName, P.ProductName;
    """, (check_id,))

    payments = query("""
        SELECT PaymentID, PaymentType, Amount, PaidAt
        FROM dbo.PAYMENT
        WHERE CheckID = ?
        ORDER BY PaymentID;
    """, (check_id,))

    paid = sum((p["Amount"] for p in payments), Decimal("0.00"))
    balance = max(check["BillTotal"] - paid, Decimal("0.00"))
    item_count = sum(l["Quantity"] for l in lines)

    categories = []
    if check["Status"] == "Open":
        products = query("""
            SELECT P.ProductID, P.ProductName, P.UnitPrice, P.CategoryID, CAT.CategoryName
            FROM dbo.PRODUCT AS P
            JOIN dbo.CATEGORY AS CAT ON CAT.CategoryID = P.CategoryID
            WHERE P.IsActive = 1 AND CAT.IsActive = 1
            ORDER BY CAT.CategoryName, P.ProductName;
        """)
        by_cat = {}
        for p in products:
            by_cat.setdefault(p["CategoryName"], []).append(p)
        categories = [{"CategoryName": k, "products": v} for k, v in by_cat.items()]

    return render_template("check.html", check=check, lines=lines, payments=payments,
                           paid=paid, balance=balance, item_count=item_count,
                           categories=categories)


@app.route("/checks/<int:check_id>/items", methods=["POST"])
def add_item(check_id):
    product_id = to_int(request.form.get("product_id"))
    quantity = to_int(request.form.get("quantity"), 1)
    if product_id is None:
        flash("Please choose a product first.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    if quantity is None or not (1 <= quantity <= 100):
        flash("Quantity must be between 1 and 100.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    product_name = scalar("SELECT ProductName FROM dbo.PRODUCT WHERE ProductID = ?;", (product_id,))
    try:
        execute("EXEC dbo.usp_AddItemToCheck @CheckID = ?, @ProductID = ?, @Quantity = ?;",
                (check_id, product_id, quantity))
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    flash(f"Added {quantity} × {product_name or 'product'} to check #{check_id}.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


@app.route("/checks/<int:check_id>/items/<int:product_id>/delete", methods=["POST"])
def remove_item(check_id, product_id):
    product_name = scalar("SELECT ProductName FROM dbo.PRODUCT WHERE ProductID = ?;", (product_id,))
    try:
        execute("DELETE FROM dbo.CHECK_DETAIL WHERE CheckID = ? AND ProductID = ?;",
                (check_id, product_id))
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    flash(f"Removed {product_name or 'item'} from check #{check_id}.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


@app.route("/checks/<int:check_id>/close", methods=["POST"])
def close_check(check_id):
    try:
        cur = db().cursor()
        cur.execute(
            "DECLARE @total decimal(12, 2); "
            "EXEC dbo.usp_CloseCheck @CheckID = ?, @BillTotal = @total OUTPUT; "
            "SELECT @total AS BillTotal;",
            (check_id,))
        total = cur.fetchone()[0]
        cur.close()
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    flash(f"Check #{check_id} closed. Bill total {money(total)} TL. The table is Empty again.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


@app.route("/checks/<int:check_id>/pay", methods=["POST"])
def pay(check_id):
    payment_type = request.form.get("payment_type", "Cash")
    if payment_type not in ("Cash", "Card"):
        flash("Payment type must be Cash or Card.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    amount = to_decimal(request.form.get("amount"))
    if amount is None or amount <= 0:
        flash("Payment amount must be greater than 0.00.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    try:
        execute("INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount) VALUES (?, ?, ?);",
                (check_id, payment_type, amount))
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    total = scalar("SELECT dbo.fn_GetCheckTotal(?);", (check_id,))
    paid = scalar("SELECT COALESCE(SUM(Amount), 0) FROM dbo.PAYMENT WHERE CheckID = ?;", (check_id,))
    if total is not None and paid is not None and paid >= total:
        flash(f"{payment_type} payment of {money(amount)} TL recorded. Check #{check_id} is paid in full.", "success")
    else:
        remaining = (total or 0) - (paid or 0)
        flash(f"{payment_type} payment of {money(amount)} TL recorded. Remaining balance: {money(remaining)} TL.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


# ---------------------------------------------------------------------------
# Reports: the analytical queries of the project
# ---------------------------------------------------------------------------
@app.route("/reports")
def reports():
    kpi = query("""
        SELECT
            (SELECT CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2))
               FROM dbo.[CHECK] AS C
               JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
              WHERE C.Status = N'Closed'
                AND CAST(C.CloseTime AS date) = CAST(GETDATE() AS date)) AS TodayRevenue,
            (SELECT COUNT(*) FROM dbo.[CHECK]
              WHERE Status = N'Closed'
                AND CAST(CloseTime AS date) = CAST(GETDATE() AS date)) AS TodayChecks,
            (SELECT COALESCE(SUM(D.Quantity), 0)
               FROM dbo.[CHECK] AS C
               JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
              WHERE C.Status = N'Closed'
                AND CAST(C.CloseTime AS date) = CAST(GETDATE() AS date)) AS TodayItems,
            (SELECT COUNT(*) FROM dbo.[TABLE] WHERE Status = N'Occupied') AS OccupiedTables,
            (SELECT COUNT(*) FROM dbo.[CHECK] WHERE Status = N'Open') AS OpenChecks
    """)[0]
    kpi["AvgCheck"] = (kpi["TodayRevenue"] / kpi["TodayChecks"]) if kpi["TodayChecks"] else Decimal("0.00")

    # Q1 - Best-selling products of the day
    best = query("""
        SELECT TOP (5)
               P.ProductName, CAT.CategoryName,
               SUM(D.Quantity) AS QuantitySold,
               CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS Revenue
        FROM dbo.[CHECK] AS C
        JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
        JOIN dbo.PRODUCT AS P ON P.ProductID = D.ProductID
        JOIN dbo.CATEGORY AS CAT ON CAT.CategoryID = P.CategoryID
        WHERE C.Status = N'Closed'
          AND CAST(C.CloseTime AS date) = CAST(GETDATE() AS date)
        GROUP BY P.ProductName, CAT.CategoryName
        ORDER BY QuantitySold DESC, Revenue DESC;
    """)
    max_qty = max((float(b["QuantitySold"]) for b in best), default=1.0) or 1.0
    for b in best:
        b["bar"] = round(float(b["QuantitySold"]) / max_qty * 100, 1)

    # Q2 - Revenue by waiter
    waiters = query("""
        SELECT W.WaiterID,
               W.FirstName + N' ' + W.LastName AS WaiterName,
               COUNT(DISTINCT C.CheckID) AS ClosedChecks,
               CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2)) AS TotalRevenue
        FROM dbo.WAITER AS W
        LEFT JOIN dbo.[CHECK] AS C
               ON C.WaiterID = W.WaiterID AND C.Status = N'Closed'
        LEFT JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
        GROUP BY W.WaiterID, W.FirstName, W.LastName
        ORDER BY TotalRevenue DESC, WaiterName;
    """)
    rev_total = sum((Decimal(str(w["TotalRevenue"])) for w in waiters), Decimal("0.00"))
    max_rev = max((float(w["TotalRevenue"]) for w in waiters), default=1.0) or 1.0
    for w in waiters:
        w["share"] = round(float(w["TotalRevenue"]) / float(rev_total) * 100, 2) if rev_total else 0.0
        w["bar"] = round(float(w["TotalRevenue"]) / max_rev * 100, 1)
    top_waiter = waiters[0] if waiters else None

    # Q7 - Payment method distribution
    payments = query("""
        SELECT P.PaymentType,
               COUNT(*) AS PaymentCount,
               COUNT(DISTINCT P.CheckID) AS ChecksPaid,
               CAST(SUM(P.Amount) AS decimal(12, 2)) AS TotalAmount,
               CAST(SUM(P.Amount) * 100.0 / (SELECT SUM(Amount) FROM dbo.PAYMENT) AS decimal(5, 2)) AS SharePercent
        FROM dbo.PAYMENT AS P
        GROUP BY P.PaymentType
        ORDER BY TotalAmount DESC;
    """)
    collected = sum((Decimal(str(p["TotalAmount"])) for p in payments), Decimal("0.00"))

    # Q10 - Sales by category (categories with at least 500.00 revenue)
    categories = query("""
        SELECT CAT.CategoryName,
               COUNT(DISTINCT P.ProductID) AS ProductsSold,
               SUM(D.Quantity) AS QuantitySold,
               CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS Revenue
        FROM dbo.CATEGORY AS CAT
        JOIN dbo.PRODUCT AS P ON P.CategoryID = CAT.CategoryID
        JOIN dbo.CHECK_DETAIL AS D ON D.ProductID = P.ProductID
        JOIN dbo.[CHECK] AS C ON C.CheckID = D.CheckID AND C.Status = N'Closed'
        GROUP BY CAT.CategoryName
        HAVING SUM(D.Quantity * D.UnitPrice) >= 500
        ORDER BY Revenue DESC;
    """)
    max_cat = max((float(c["Revenue"]) for c in categories), default=1.0) or 1.0
    for c in categories:
        c["bar"] = round(float(c["Revenue"]) / max_cat * 100, 1)

    # Q11 - Revenue of the last 7 days
    days = query("""
        WITH Last7Days AS (
            SELECT CAST(DATEADD(DAY, -d.n, CAST(GETDATE() AS date)) AS date) AS SaleDate
            FROM (VALUES (0), (1), (2), (3), (4), (5), (6)) AS d(n)
        )
        SELECT D.SaleDate,
               FORMAT(D.SaleDate, N'ddd', N'en-US') AS DayName,
               COUNT(DISTINCT C.CheckID) AS ClosedChecks,
               CAST(COALESCE(SUM(CD.Quantity * CD.UnitPrice), 0) AS decimal(12, 2)) AS Revenue
        FROM Last7Days AS D
        LEFT JOIN dbo.[CHECK] AS C
               ON CAST(C.CloseTime AS date) = D.SaleDate AND C.Status = N'Closed'
        LEFT JOIN dbo.CHECK_DETAIL AS CD ON CD.CheckID = C.CheckID
        GROUP BY D.SaleDate
        ORDER BY D.SaleDate DESC;
    """)
    days = list(reversed(days))  # oldest -> newest for the chart
    max_day = max((float(d["Revenue"]) for d in days), default=1.0) or 1.0
    for d in days:
        d["bar"] = round(float(d["Revenue"]) / max_day * 100, 1)
        d["is_today"] = (d["SaleDate"] == dt.date.today())

    open_checks = query("SELECT * FROM dbo.vw_OpenTableSummary ORDER BY TableNumber;")

    return render_template("reports.html", kpi=kpi, best=best, waiters=waiters,
                           top_waiter=top_waiter, rev_total=rev_total, payments=payments,
                           collected=collected, categories=categories, days=days,
                           max_day=max_day, open_checks=open_checks)


# ---------------------------------------------------------------------------
# Health check and error pages
# ---------------------------------------------------------------------------
@app.route("/healthz")
def healthz():
    try:
        info = query("""
            SELECT DB_NAME() AS DatabaseName, @@SERVERNAME AS ServerName,
                   (SELECT COUNT(*) FROM dbo.[CHECK]) AS Checks,
                   (SELECT COUNT(*) FROM dbo.[TABLE]) AS Tables;
        """)[0]
        return jsonify(status="ok", **info)
    except pyodbc.Error as exc:
        return jsonify(status="error", error=friendly_error(exc)), 503


@app.errorhandler(404)
def not_found(_exc):
    return render_template("error.html", code=404, title="Page not found",
                           message="The page or check you are looking for does not exist."), 404


@app.errorhandler(500)
def server_error(exc):
    original = getattr(exc, "original_exception", exc)
    return render_template("error.html", code=500, title="Something went wrong",
                           message=friendly_error(original), hint=DB_HINT), 500


def _check_connection():
    """CLI helper: python app/app.py --check"""
    try:
        info = query("""
            SELECT DB_NAME() AS DatabaseName, @@SERVERNAME AS ServerName,
                   (SELECT COUNT(*) FROM dbo.[CHECK]) AS Checks,
                   (SELECT COUNT(*) FROM dbo.[TABLE]) AS Tables,
                   (SELECT COUNT(*) FROM dbo.[TABLE] WHERE Status = N'Occupied') AS Occupied;
        """)[0]
    except pyodbc.Error as exc:
        print("Database connection FAILED:", friendly_error(exc))
        print(DB_HINT)
        return 1
    print("Database connection OK")
    print("  Server   :", info["ServerName"])
    print("  Database :", info["DatabaseName"])
    print("  Tables   : %s (%s occupied)" % (info["Tables"], info["Occupied"]))
    print("  Checks   :", info["Checks"])
    print("  Driver   :", _pick_driver())
    return 0


if __name__ == "__main__":
    if "--check" in sys.argv:
        with app.app_context():
            sys.exit(_check_connection())
    host = os.environ.get("HOST", "127.0.0.1")
    port = int(os.environ.get("PORT", "5000"))
    print(f"CafeCheckDB web interface: http://{host}:{port}  (Ctrl+C to stop)")
    app.run(host=host, port=port, debug=False)
