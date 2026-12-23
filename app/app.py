# -*- coding: utf-8 -*-
"""
CafeCheckDB - Cafe ve Restoran Online Adisyon/Hesap Sistemi
BMU1211 Veritabanı ve Yönetim Dönem Projesi için web arayüzü.

Uygulama, CafeCheckDB veritabanı üzerinde ince bir sunum katmanıdır:

* okumalar proje görünümleri ve işlevleri üzerinden yapılır
  (vw_TableStatus, vw_OpenTableSummary, vw_WaiterRevenue, fn_GetCheckTotal, ...)
* yazımlar proje saklı yordamları ve tetikleyicileri üzerinden yapılır
  (usp_OpenCheck, usp_AddItemToCheck, usp_CloseCheck, TR_PAYMENT_ValidatePayment,
  TR_CHECK_DETAIL_BlockClosed, TR_CHECK_SyncTableStatus)
* renkler (yeşil = Boş, kırmızı = Dolu) yalnızca bu arayüz katmanında vardır;
  veritabanı TABLE.Status sütununda 'Empty' veya 'Occupied' metnini saklar.

Çalıştırma:  py -3 app/app.py     ->  http://127.0.0.1:5000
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

DB_HINT = ("SQL Server'ın çalıştığından, CafeCheckDB veritabanının bulunduğundan "
           "(BMU1211_Takim00_Betik.sql bir kez çalıştırıldı mı?) ve CAFECHECK_SERVER ya da "
           "CAFECHECK_CONN ayarlarının doğru sunucuyu gösterdiğinden emin olun.")


# ---------------------------------------------------------------------------
# Veritabanı Bağlantısı
# ---------------------------------------------------------------------------
def _pick_driver():
    """SQL Server için en iyi kurulu ODBC sürücüsünü seçer."""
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
    """ODBC bağlantı dizesini oluşturur (CAFECHECK_CONN ile değiştirilebilir)."""
    if os.environ.get("CAFECHECK_CONN"):
        return os.environ["CAFECHECK_CONN"]
    driver = os.environ.get("CAFECHECK_DRIVER") or _pick_driver()
    server = os.environ.get("CAFECHECK_SERVER", r"(localdb)\MSSQLLocalDB")
    database = os.environ.get("CAFECHECK_DB", "CafeCheckDB")
    return ("DRIVER={%s};SERVER=%s;DATABASE=%s;Trusted_Connection=yes;"
            "TrustServerCertificate=yes;APP=CafeCheckDB Web;" % (driver, server, database))


def db():
    """İstek başına bir bağlantı döndürür (autocommit: saklı yordamlar kendi işlemlerini yönetir)."""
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
# Yardımcı Fonksiyonlar
# ---------------------------------------------------------------------------
DB_ERRORS_TR = {
    "Table does not exist": "Masa bulunamadı",
    "Table is already occupied": "Masa zaten dolu",
    "Waiter does not exist or is not active": "Garson bulunamadı veya aktif değil",
    "Guest count must be between 1 and 30": "Misafir sayısı 1 ile 30 arasında olmalıdır",
    "Check does not exist": "Adisyon bulunamadı",
    "Items can only be added to an open check": "Kalem yalnızca açık adisyona eklenebilir",
    "Quantity must be between 1 and 100": "Adet 1 ile 100 arasında olmalıdır",
    "Product does not exist": "Ürün bulunamadı",
    "Product is not active and cannot be ordered": "Ürün pasif olduğu için sipariş edilemez",
    "Only an open check can be closed": "Yalnızca açık bir adisyon kapatılabilir",
    "An empty check cannot be closed": "Boş adisyon kapatılamaz",
    "Close time must be after open time": "Kapanış zamanı açılış zamanından sonra olmalıdır",
    "Items of a closed or cancelled check cannot be inserted, updated or deleted":
        "Kapatılmış veya iptal edilmiş adisyonun kalemleri eklenemez, güncellenemez veya silinemez",
    "Payments can only be recorded for a closed check":
        "Ödeme yalnızca kapatılmış adisyona kaydedilebilir",
    "Total payments for a check cannot exceed the bill total":
        "Bir adisyon için toplam ödeme, hesap toplamını aşamaz",
}


def friendly_error(exc):
    """Kullanıcı için okunabilir, Türkçe hata metnini döndürür."""
    msg = str(exc)
    m = re.search(r"\[SQL Server\]\s*(.+?)(?:\s*\(\d+\)\s*\(SQL|\s*\(SQL|$)", msg, re.S)
    if m:
        text = m.group(1).strip().rstrip(".")
        return DB_ERRORS_TR.get(text, text)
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


LOC_TR = {"Indoor": "İç Mekan", "Garden": "Bahçe", "Terrace": "Teras"}


@app.template_filter("loc")
def loc_tr(value):
    return LOC_TR.get(value, value)


@app.context_processor
def inject_globals():
    return {"now": dt.datetime.now().strftime("%d.%m.%Y · %H:%M")}


# ---------------------------------------------------------------------------
# Dashboard: masa durumu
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
        flash("Lütfen adisyonu açacak garsonu seçin.", "error")
        return redirect(url_for("dashboard"))
    if guest_count is None or not (1 <= guest_count <= 30):
        flash("Misafir sayısı 1 ile 30 arasında olmalıdır.", "error")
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
    flash(f"Adisyon #{new_id} açıldı. Masa artık Dolu.", "success")
    return redirect(url_for("check_detail", check_id=new_id))


# ---------------------------------------------------------------------------
# Adisyonlar: liste ve detay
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
        flash("Lütfen önce bir ürün seçin.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    if quantity is None or not (1 <= quantity <= 100):
        flash("Miktar 1 ile 100 arasında olmalıdır.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    product_name = scalar("SELECT ProductName FROM dbo.PRODUCT WHERE ProductID = ?;", (product_id,))
    try:
        execute("EXEC dbo.usp_AddItemToCheck @CheckID = ?, @ProductID = ?, @Quantity = ?;",
                (check_id, product_id, quantity))
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    flash(f"Adisyon #{check_id}: {quantity} × {product_name or 'ürün'} eklendi.", "success")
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
    flash(f"Adisyon #{check_id}: {product_name or 'kalem'} silindi.", "success")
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
    flash(f"Adisyon #{check_id} kapatıldı. Hesap toplamı {money(total)} TL. Masa tekrar Boş.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


@app.route("/checks/<int:check_id>/pay", methods=["POST"])
def pay(check_id):
    payment_type = request.form.get("payment_type", "Cash")
    if payment_type not in ("Cash", "Card"):
        flash("Ödeme tipi Cash veya Card olmalıdır.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    amount = to_decimal(request.form.get("amount"))
    if amount is None or amount <= 0:
        flash("Ödeme tutarı 0.00'dan büyük olmalıdır.", "error")
        return redirect(url_for("check_detail", check_id=check_id))
    try:
        execute("INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount) VALUES (?, ?, ?);",
                (check_id, payment_type, amount))
    except pyodbc.Error as exc:
        flash(friendly_error(exc), "error")
        return redirect(url_for("check_detail", check_id=check_id))
    total = scalar("SELECT dbo.fn_GetCheckTotal(?);", (check_id,))
    paid = scalar("SELECT COALESCE(SUM(Amount), 0) FROM dbo.PAYMENT WHERE CheckID = ?;", (check_id,))
    pt_label = "Nakit" if payment_type == "Cash" else "Kart"
    if total is not None and paid is not None and paid >= total:
        flash(f"{pt_label} ödemesi {money(amount)} TL kaydedildi. Adisyon #{check_id} tam ödendi.", "success")
    else:
        remaining = (total or 0) - (paid or 0)
        flash(f"{pt_label} ödemesi {money(amount)} TL kaydedildi. Kalan bakiye: {money(remaining)} TL.", "success")
    return redirect(url_for("check_detail", check_id=check_id))


# ---------------------------------------------------------------------------
# Raporlar: projenin analitik sorguları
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

    # Q1 - Günün en çok satan ürünleri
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

    # Q2 - Garson bazlı cirolar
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

    # Q7 - Ödeme yöntemi dağılımı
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

    # Q10 - Kategori bazlı satışlar (en az 500.00 TL cirosu olanlar)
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

    # Q11 - Son 7 günün cirosu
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
    days = list(reversed(days))  # en eskiden en yeniye (grafik için)
    day_tr = {"Mon": "Pzt", "Tue": "Sal", "Wed": "Çar", "Thu": "Per",
              "Fri": "Cum", "Sat": "Cmt", "Sun": "Paz"}
    max_day = max((float(d["Revenue"]) for d in days), default=1.0) or 1.0
    for d in days:
        d["bar"] = round(float(d["Revenue"]) / max_day * 100, 1)
        d["is_today"] = (d["SaleDate"] == dt.date.today())
        d["DayName"] = day_tr.get(str(d["DayName"]).strip(), d["DayName"])

    open_checks = query("SELECT * FROM dbo.vw_OpenTableSummary ORDER BY TableNumber;")

    return render_template("reports.html", kpi=kpi, best=best, waiters=waiters,
                           top_waiter=top_waiter, rev_total=rev_total, payments=payments,
                           collected=collected, categories=categories, days=days,
                           max_day=max_day, open_checks=open_checks)


# ---------------------------------------------------------------------------
# Sağlık kontrolü ve hata sayfaları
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
    return render_template("error.html", code=404, title="Sayfa bulunamadı",
                           message="Aradığınız sayfa veya adisyon mevcut değil."), 404


@app.errorhandler(500)
def server_error(exc):
    original = getattr(exc, "original_exception", exc)
    return render_template("error.html", code=500, title="Bir hata oluştu",
                           message=friendly_error(original), hint=DB_HINT), 500


def _check_connection():
    """CLI yardımcı: py -3 app/app.py --check"""
    try:
        info = query("""
            SELECT DB_NAME() AS DatabaseName, @@SERVERNAME AS ServerName,
                   (SELECT COUNT(*) FROM dbo.[CHECK]) AS Checks,
                   (SELECT COUNT(*) FROM dbo.[TABLE]) AS Tables,
                   (SELECT COUNT(*) FROM dbo.[TABLE] WHERE Status = N'Occupied') AS Occupied;
        """)[0]
    except pyodbc.Error as exc:
        print("Veritabanı bağlantısı BAŞARISIZ:", friendly_error(exc))
        print(DB_HINT)
        return 1
    print("Veritabanı bağlantısı TAMAM")
    print("  Sunucu   :", info["ServerName"])
    print("  Veritabanı:", info["DatabaseName"])
    print("  Tablolar : %s (%s dolu)" % (info["Tables"], info["Occupied"]))
    print("  Adisyonlar:", info["Checks"])
    print("  Sürücü   :", _pick_driver())
    return 0


if __name__ == "__main__":
    if "--check" in sys.argv:
        with app.app_context():
            sys.exit(_check_connection())
    host = os.environ.get("HOST", "127.0.0.1")
    port = int(os.environ.get("PORT", "5000"))
    print(f"CafeCheckDB web arayüzü: http://{host}:{port}  (Ctrl+C ile durdur)")
    app.run(host=host, port=port, debug=False)