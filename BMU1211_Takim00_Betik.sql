/* =====================================================================
   BMU1211 - VERİTABANI VE YÖNETİM - DÖNEM PROJESİ
   Proje    : Kafe ve Restoran Online Adisyon / Hesap Sistemi
   Veritabanı: CafeCheckDB
   Betik    : BMU1211_Takim00_Betik.sql
   Test     : Microsoft SQL Server 2025 (17.0) - T-SQL / SSMS uyumlu
   ---------------------------------------------------------------------
   İÇİNDEKİLER
     1. VERİTABANI VE TABLOLAR
     2. ÖRNEK VERİLER
     3. VERİ İŞLEME (INSERT / UPDATE / DELETE)
     4. SORGULAR
     5. GÖRÜNÜMLER VE DİZİNLER
     6. SAKLI YORDAMLAR, İŞLEV VE TETİKLEYİCİLER
     7. GÜVENLİK, İŞLEM YÖNETİMİ VE YEDEKLEME/GERİ YÜKLEME
   ===================================================================== */

/* =====================================================================
   1. VERİTABANI VE TABLOLAR
   ===================================================================== */
USE master;
GO

IF DB_ID(N'CafeCheckDB') IS NOT NULL
BEGIN
    ALTER DATABASE [CafeCheckDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE [CafeCheckDB];
END;
GO

CREATE DATABASE [CafeCheckDB];
GO

USE [CafeCheckDB];
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
SET NOCOUNT ON;
GO

/* ---------------------------------------------------------------------
   1.1 CATEGORY : menü kategorileri (arama tablosu)
   --------------------------------------------------------------------- */
CREATE TABLE dbo.CATEGORY (
    CategoryID     int           NOT NULL IDENTITY(1, 1),
    CategoryName   nvarchar(50)  NOT NULL,
    Description    nvarchar(200) NULL,
    IsActive       bit           NOT NULL CONSTRAINT DF_CATEGORY_IsActive DEFAULT (1),
    CONSTRAINT PK_CATEGORY PRIMARY KEY (CategoryID),
    CONSTRAINT UQ_CATEGORY_Name UNIQUE (CategoryName),
    CONSTRAINT CK_CATEGORY_Name
        CHECK (LEN(LTRIM(RTRIM(CategoryName))) >= 2)
);
GO

/* ---------------------------------------------------------------------
   1.2 PRODUCT : menü ürünleri; güncel liste fiyatı burada tutulur
   --------------------------------------------------------------------- */
CREATE TABLE dbo.PRODUCT (
    ProductID     int            NOT NULL IDENTITY(1, 1),
    CategoryID    int            NOT NULL,
    ProductName   nvarchar(80)   NOT NULL,
    UnitPrice     decimal(10, 2) NOT NULL,
    IsActive      bit            NOT NULL CONSTRAINT DF_PRODUCT_IsActive DEFAULT (1),
    CONSTRAINT PK_PRODUCT PRIMARY KEY (ProductID),
    CONSTRAINT UQ_PRODUCT_Name UNIQUE (ProductName),
    CONSTRAINT FK_PRODUCT_CATEGORY FOREIGN KEY (CategoryID)
        REFERENCES dbo.CATEGORY (CategoryID),
    CONSTRAINT CK_PRODUCT_UnitPrice
        CHECK (UnitPrice > 0 AND UnitPrice <= 10000),
    CONSTRAINT CK_PRODUCT_Name
        CHECK (LEN(LTRIM(RTRIM(ProductName))) >= 2)
);
GO

/* ---------------------------------------------------------------------
   1.3 WAITER : servis personeli
   --------------------------------------------------------------------- */
CREATE TABLE dbo.WAITER (
    WaiterID     int          NOT NULL IDENTITY(1, 1),
    FirstName    nvarchar(40) NOT NULL,
    LastName     nvarchar(40) NOT NULL,
    Phone        varchar(15)  NOT NULL,
    HireDate     date         NOT NULL,
    IsActive     bit          NOT NULL CONSTRAINT DF_WAITER_IsActive DEFAULT (1),
    CONSTRAINT PK_WAITER PRIMARY KEY (WaiterID),
    CONSTRAINT UQ_WAITER_Phone UNIQUE (Phone),
    CONSTRAINT CK_WAITER_Phone
        CHECK (LEN(Phone) = 11 AND Phone NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_WAITER_Name
        CHECK (LEN(LTRIM(RTRIM(FirstName))) >= 2
           AND LEN(LTRIM(RTRIM(LastName))) >= 2)
);
GO

/* ---------------------------------------------------------------------
   1.4 TABLE : yemek masaları. Arayüz için saklanan tek durum bilgisi
       Status sütunudur (N'Empty' = yeşil, N'Occupied' = kırmızı);
       renklerin kendisi arayüz katmanına aittir.
   --------------------------------------------------------------------- */
CREATE TABLE dbo.[TABLE] (
    TableID       int          NOT NULL IDENTITY(1, 1),
    TableNumber   int          NOT NULL,
    Capacity      tinyint      NOT NULL,
    Location      nvarchar(20) NOT NULL CONSTRAINT DF_TABLE_Location DEFAULT (N'Indoor'),
    Status        nvarchar(10) NOT NULL CONSTRAINT DF_TABLE_Status DEFAULT (N'Empty'),
    CONSTRAINT PK_TABLE PRIMARY KEY (TableID),
    CONSTRAINT UQ_TABLE_Number UNIQUE (TableNumber),
    CONSTRAINT CK_TABLE_Capacity CHECK (Capacity BETWEEN 1 AND 20),
    CONSTRAINT CK_TABLE_Status CHECK (Status IN (N'Empty', N'Occupied')),
    CONSTRAINT CK_TABLE_Location
        CHECK (Location IN (N'Indoor', N'Garden', N'Terrace')),
    CONSTRAINT CK_TABLE_Number CHECK (TableNumber > 0)
);
GO

/* ---------------------------------------------------------------------
   1.5 CHECK : müşteri adisyonu / hesabı.
       Adisyon dolu bir masada açılır ve hesap kesildiğinde kapatılır.
       Adisyon açıkken CloseTime NULL değerdedir.
   --------------------------------------------------------------------- */
CREATE TABLE dbo.[CHECK] (
    CheckID       int          NOT NULL IDENTITY(1, 1),
    TableID       int          NOT NULL,
    WaiterID      int          NOT NULL,
    GuestCount    tinyint      NOT NULL CONSTRAINT DF_CHECK_GuestCount DEFAULT (1),
    OpenTime      datetime2(7) NOT NULL CONSTRAINT DF_CHECK_OpenTime DEFAULT (SYSDATETIME()),
    CloseTime     datetime2(7) NULL,
    Status        nvarchar(10) NOT NULL CONSTRAINT DF_CHECK_Status DEFAULT (N'Open'),
    CONSTRAINT PK_CHECK PRIMARY KEY (CheckID),
    CONSTRAINT FK_CHECK_TABLE FOREIGN KEY (TableID)
        REFERENCES dbo.[TABLE] (TableID),
    CONSTRAINT FK_CHECK_WAITER FOREIGN KEY (WaiterID)
        REFERENCES dbo.WAITER (WaiterID),
    CONSTRAINT CK_CHECK_Status
        CHECK (Status IN (N'Open', N'Closed', N'Cancelled')),
    CONSTRAINT CK_CHECK_GuestCount CHECK (GuestCount BETWEEN 1 AND 30),
    CONSTRAINT CK_CHECK_Times
        CHECK (CloseTime IS NULL OR CloseTime > OpenTime),
    CONSTRAINT CK_CHECK_StatusTimes
        CHECK ((Status = N'Open' AND CloseTime IS NULL)
            OR (Status IN (N'Closed', N'Cancelled') AND CloseTime IS NOT NULL))
);
GO

/* ---------------------------------------------------------------------
   1.6 CHECK_DETAIL : CHECK ile PRODUCT arasındaki M:N bağlantı tablosu.
       Birincil anahtar (CheckID, ProductID); UnitPrice, ürün sipariş
       edildiği anda alınan fiyat anlık görüntüsüdür, güncel PRODUCT
       fiyatı değildir.
   --------------------------------------------------------------------- */
CREATE TABLE dbo.CHECK_DETAIL (
    CheckID       int            NOT NULL,
    ProductID     int            NOT NULL,
    Quantity      smallint       NOT NULL,
    UnitPrice     decimal(10, 2) NOT NULL,
    AddedAt       datetime2(7)   NOT NULL CONSTRAINT DF_CHECK_DETAIL_AddedAt DEFAULT (SYSDATETIME()),
    Note          nvarchar(120)  NULL,
    CONSTRAINT PK_CHECK_DETAIL PRIMARY KEY (CheckID, ProductID),
    CONSTRAINT FK_CHECK_DETAIL_CHECK FOREIGN KEY (CheckID)
        REFERENCES dbo.[CHECK] (CheckID),
    CONSTRAINT FK_CHECK_DETAIL_PRODUCT FOREIGN KEY (ProductID)
        REFERENCES dbo.PRODUCT (ProductID),
    CONSTRAINT CK_CHECK_DETAIL_Quantity CHECK (Quantity BETWEEN 1 AND 100),
    CONSTRAINT CK_CHECK_DETAIL_UnitPrice CHECK (UnitPrice > 0)
);
GO

/* ---------------------------------------------------------------------
   1.7 PAYMENT : nakit / kart ödemeleri. Bir adisyon birden fazla
       taksitte ödenebilir (parçalı ödeme); toplam ödeme hesabı aşamaz.
   --------------------------------------------------------------------- */
CREATE TABLE dbo.PAYMENT (
    PaymentID     int            NOT NULL IDENTITY(1, 1),
    CheckID       int            NOT NULL,
    PaymentType   nvarchar(10)   NOT NULL,
    Amount        decimal(10, 2) NOT NULL,
    PaidAt        datetime2(7)   NOT NULL CONSTRAINT DF_PAYMENT_PaidAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_PAYMENT PRIMARY KEY (PaymentID),
    CONSTRAINT FK_PAYMENT_CHECK FOREIGN KEY (CheckID)
        REFERENCES dbo.[CHECK] (CheckID),
    CONSTRAINT CK_PAYMENT_Type CHECK (PaymentType IN (N'Cash', N'Card')),
    CONSTRAINT CK_PAYMENT_Amount CHECK (Amount > 0)
);
GO

/* =====================================================================
   2. ÖRNEK VERİLER
   Aşağıdaki tüm kişisel veriler kurgusaldır. Kapatılmış adisyonların
   tarihleri betiğin çalıştırıldığı güne göre göreli tanımlanmıştır;
   böylece "bugün" sorguları her zaman anlamlı satırlar döndürür.
   ===================================================================== */
DECLARE @Today     date = CAST(GETDATE() AS date);
DECLARE @Yesterday date = DATEADD(DAY, -1, @Today);

/* ---------------------------------------------------------------------
   2.1 CATEGORY (10 satır)
   --------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.CATEGORY ON;
INSERT INTO dbo.CATEGORY (CategoryID, CategoryName, Description, IsActive) VALUES
(1,  N'Sıcak İçecekler', N'Çay, bitki çayı ve sıcak çikolata', 1),
(2,  N'Soğuk İçecekler', N'Limonata, ayran ve gazlı içecekler', 1),
(3,  N'Kahvaltı',        N'Kahvaltı tabakları ve menemen', 1),
(4,  N'Çorbalar',        N'Günlük sıcak çorbalar', 1),
(5,  N'Ana Yemekler',    N'Izgara ve ev yemekleri', 1),
(6,  N'Fast Food',       N'Burger menüleri', 1),
(7,  N'Salatalar',       N'Taze salata çeşitleri', 1),
(8,  N'Tatlılar',        N'Sütlü ve meyveli tatlılar', 1),
(9,  N'Atıştırmalıklar', N'Kızartmalar ve börekler', 1),
(10, N'Kahveler',        N'Sıcak ve soğuk kahve çeşitleri', 1);
SET IDENTITY_INSERT dbo.CATEGORY OFF;

/* ---------------------------------------------------------------------
   2.2 PRODUCT (26 satır; ProductID 26 bilinçli olarak pasiftir)
   --------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.PRODUCT ON;
INSERT INTO dbo.PRODUCT (ProductID, CategoryID, ProductName, UnitPrice, IsActive) VALUES
(1,  1,  N'Çay',                 15.00, 1),
(2,  1,  N'Bitki Çayı',          30.00, 1),
(3,  1,  N'Sıcak Çikolata',      45.00, 1),
(4,  2,  N'Limonata',            40.00, 1),
(5,  2,  N'Ayran',               20.00, 1),
(6,  2,  N'Kola',                35.00, 1),
(7,  3,  N'Serpme Kahvaltı',    220.00, 1),
(8,  3,  N'Menemen',             95.00, 1),
(9,  3,  N'Simit Tabağı',        60.00, 1),
(10, 4,  N'Mercimek Çorbası',    70.00, 1),
(11, 4,  N'Tavuk Çorbası',       80.00, 1),
(12, 5,  N'Izgara Köfte',       180.00, 1),
(13, 5,  N'Tavuk Şiş',          190.00, 1),
(14, 5,  N'Etli Kuru Fasulye',  160.00, 1),
(15, 6,  N'Cheeseburger Menü',  170.00, 1),
(16, 6,  N'Tavuk Burger Menü',  160.00, 1),
(17, 7,  N'Sezar Salata',       140.00, 1),
(18, 7,  N'Çoban Salata',        90.00, 1),
(19, 8,  N'Sütlaç',              60.00, 1),
(20, 8,  N'Cheesecake',         110.00, 1),
(21, 9,  N'Patates Kızartması',  70.00, 1),
(22, 9,  N'Sigara Böreği',       55.00, 1),
(23, 10, N'Türk Kahvesi',        50.00, 1),
(24, 10, N'Latte',               85.00, 1),
(25, 10, N'Amerikano',           75.00, 1),
(26, 8,  N'Mevsim Meyveli Pasta',95.00, 0);
SET IDENTITY_INSERT dbo.PRODUCT OFF;

/* ---------------------------------------------------------------------
   2.3 WAITER (10 satır, kurgusal telefon numaraları)
   --------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.WAITER ON;
INSERT INTO dbo.WAITER (WaiterID, FirstName, LastName, Phone, HireDate, IsActive) VALUES
(1,  N'Ahmet',   N'Yılmaz', '05320000001', '2024-03-11', 1),
(2,  N'Elif',    N'Demir',  '05320000002', '2024-06-03', 1),
(3,  N'Mehmet',  N'Kaya',   '05320000003', '2024-09-16', 1),
(4,  N'Zeynep',  N'Çelik',  '05320000004', '2025-01-13', 1),
(5,  N'Mustafa', N'Şahin',  '05320000005', '2025-02-24', 1),
(6,  N'Fatma',   N'Yıldız', '05320000006', '2025-05-05', 1),
(7,  N'Emre',    N'Aydın',  '05320000007', '2025-07-14', 1),
(8,  N'Merve',   N'Arslan', '05320000008', '2025-10-06', 1),
(9,  N'Can',     N'Doğan',  '05320000009', '2026-01-12', 1),
(10, N'Selin',   N'Koç',    '05320000010', '2026-04-20', 1);
SET IDENTITY_INSERT dbo.WAITER OFF;

/* ---------------------------------------------------------------------
   2.4 TABLE (10 satır, başlangıçta tümü Empty)
   --------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.[TABLE] ON;
INSERT INTO dbo.[TABLE] (TableID, TableNumber, Capacity, Location, Status) VALUES
(1,  1,  2, N'Indoor',  N'Empty'),
(2,  2,  4, N'Indoor',  N'Empty'),
(3,  3,  4, N'Garden',  N'Empty'),
(4,  4,  6, N'Indoor',  N'Empty'),
(5,  5,  2, N'Terrace', N'Empty'),
(6,  6,  4, N'Garden',  N'Empty'),
(7,  7,  6, N'Indoor',  N'Empty'),
(8,  8,  8, N'Garden',  N'Empty'),
(9,  9,  4, N'Terrace', N'Empty'),
(10, 10, 2, N'Indoor',  N'Empty');
SET IDENTITY_INSERT dbo.[TABLE] OFF;

/* ---------------------------------------------------------------------
   2.5 CHECK (14 satır: 11 kapalı, 3 açık)
   --------------------------------------------------------------------- */
SET IDENTITY_INSERT dbo.[CHECK] ON;
INSERT INTO dbo.[CHECK] (CheckID, TableID, WaiterID, GuestCount, OpenTime, CloseTime, Status) VALUES
(1,  1,  1, 2, DATEADD(MINUTE, 555,  CAST(@Yesterday AS datetime2(0))), DATEADD(MINUTE, 605,  CAST(@Yesterday AS datetime2(0))), N'Closed'),
(2,  3,  2, 4, DATEADD(MINUTE, 750,  CAST(@Yesterday AS datetime2(0))), DATEADD(MINUTE, 820,  CAST(@Yesterday AS datetime2(0))), N'Closed'),
(3,  4,  3, 3, DATEADD(MINUTE, 1090, CAST(@Yesterday AS datetime2(0))), DATEADD(MINUTE, 1165, CAST(@Yesterday AS datetime2(0))), N'Closed'),
(4,  6,  4, 2, DATEADD(MINUTE, 1200, CAST(@Yesterday AS datetime2(0))), DATEADD(MINUTE, 1270, CAST(@Yesterday AS datetime2(0))), N'Closed'),
(5,  1,  1, 2, DATEADD(MINUTE, 510,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 550,  CAST(@Today AS datetime2(0))),     N'Closed'),
(6,  3,  2, 3, DATEADD(MINUTE, 540,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 595,  CAST(@Today AS datetime2(0))),     N'Closed'),
(7,  4,  5, 4, DATEADD(MINUTE, 615,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 680,  CAST(@Today AS datetime2(0))),     N'Closed'),
(8,  6,  3, 2, DATEADD(MINUTE, 660,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 705,  CAST(@Today AS datetime2(0))),     N'Closed'),
(9,  7,  6, 5, DATEADD(MINUTE, 725,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 810,  CAST(@Today AS datetime2(0))),     N'Closed'),
(10, 8,  7, 2, DATEADD(MINUTE, 740,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 785,  CAST(@Today AS datetime2(0))),     N'Closed'),
(11, 10, 8, 4, DATEADD(MINUTE, 790,  CAST(@Today AS datetime2(0))),     DATEADD(MINUTE, 865,  CAST(@Today AS datetime2(0))),     N'Closed'),
(12, 2,  9, 2, DATEADD(MINUTE, -40,  SYSDATETIME()), NULL, N'Open'),
(13, 5,  10, 4, DATEADD(MINUTE, -30, SYSDATETIME()), NULL, N'Open'),
(14, 9,  2, 2, DATEADD(MINUTE, -20, SYSDATETIME()), NULL, N'Open');
SET IDENTITY_INSERT dbo.[CHECK] OFF;

/* ---------------------------------------------------------------------
   2.6 CHECK_DETAIL (53 satır). AddedAt, adisyonun OpenTime değerinden türetilir.
   --------------------------------------------------------------------- */
INSERT INTO dbo.CHECK_DETAIL (CheckID, ProductID, Quantity, UnitPrice, AddedAt, Note)
SELECT v.CheckID, v.ProductID, v.Quantity, v.UnitPrice,
       DATEADD(MINUTE, v.AddMinutes, C.OpenTime), v.Note
FROM (VALUES
    (1,  8,  2,  95.00,  5, NULL),
    (1,  1,  4,  15.00,  6, NULL),
    (1,  9,  1,  60.00,  8, NULL),
    (2,  12, 2, 180.00,  5, N'Bir porsiyon az pişmiş'),
    (2,  13, 1, 190.00,  6, NULL),
    (2,  10, 2,  70.00,  7, NULL),
    (2,  4,  4,  40.00, 10, NULL),
    (2,  20, 2, 110.00, 55, NULL),
    (3,  14, 2, 160.00,  5, NULL),
    (3,  11, 1,  80.00,  6, NULL),
    (3,  5,  2,  20.00,  7, NULL),
    (3,  19, 2,  60.00, 50, NULL),
    (4,  15, 1, 170.00,  5, NULL),
    (4,  16, 1, 160.00,  6, NULL),
    (4,  21, 1,  70.00,  8, NULL),
    (4,  6,  2,  35.00,  9, NULL),
    (5,  7,  1, 220.00,  5, NULL),
    (5,  1,  2,  15.00,  6, NULL),
    (5,  23, 1,  50.00, 30, NULL),
    (6,  8,  2,  95.00,  5, N'Soğansız'),
    (6,  1,  3,  15.00,  6, NULL),
    (6,  24, 1,  85.00, 10, NULL),
    (6,  9,  1,  60.00, 12, NULL),
    (7,  12, 1, 180.00,  5, NULL),
    (7,  13, 1, 190.00,  6, NULL),
    (7,  17, 1, 140.00,  8, NULL),
    (7,  4,  2,  40.00, 10, NULL),
    (7,  1,  2,  15.00, 12, NULL),
    (8,  15, 2, 170.00,  5, N'Ketçapsız'),
    (8,  6,  2,  35.00,  6, NULL),
    (8,  21, 1,  70.00,  7, NULL),
    (9,  7,  1, 220.00,  5, N'İki kişilik'),
    (9,  12, 1, 180.00,  8, NULL),
    (9,  13, 1, 190.00,  9, NULL),
    (9,  17, 1, 140.00, 12, NULL),
    (9,  4,  3,  40.00, 15, NULL),
    (9,  20, 2, 110.00, 50, NULL),
    (9,  23, 2,  50.00, 60, NULL),
    (10, 10, 2,  70.00,  5, NULL),
    (10, 14, 1, 160.00,  7, NULL),
    (10, 5,  2,  20.00,  8, NULL),
    (10, 19, 1,  60.00, 45, NULL),
    (11, 12, 2, 180.00,  5, NULL),
    (11, 16, 1, 160.00,  6, NULL),
    (11, 18, 2,  90.00,  8, NULL),
    (11, 22, 1,  55.00, 10, NULL),
    (11, 24, 2,  85.00, 12, NULL),
    (11, 25, 1,  75.00, 20, NULL),
    (12, 25, 1,  75.00,  3, NULL),
    (12, 20, 1, 110.00,  8, NULL),
    (13, 13, 2, 190.00,  3, NULL),
    (13, 4,  2,  40.00,  5, NULL),
    (13, 17, 1, 140.00, 10, N'Az soslu')
) AS v (CheckID, ProductID, Quantity, UnitPrice, AddMinutes, Note)
JOIN dbo.[CHECK] AS C ON C.CheckID = v.CheckID;

/* ---------------------------------------------------------------------
   2.7 PAYMENT (13 satır; adisyon 1 ve 7 Nakit + Kart olarak parçalı)
   --------------------------------------------------------------------- */
INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
SELECT v.CheckID, v.PaymentType, v.Amount,
       DATEADD(MINUTE, v.PayMinutes, CAST(DATEADD(DAY, v.DayOffset, @Today) AS datetime2(0)))
FROM (VALUES
    (1,  -1, 605, N'Cash',  200.00),
    (1,  -1, 606, N'Card',  110.00),
    (2,  -1, 820, N'Card', 1070.00),
    (3,  -1, 1165, N'Cash', 560.00),
    (4,  -1, 1270, N'Card', 470.00),
    (5,   0, 550, N'Cash',  300.00),
    (6,   0, 595, N'Card',  380.00),
    (7,   0, 680, N'Cash',  300.00),
    (7,   0, 681, N'Card',  320.00),
    (8,   0, 705, N'Card',  480.00),
    (9,   0, 810, N'Card', 1170.00),
    (10,  0, 785, N'Cash',  400.00),
    (11,  0, 865, N'Card', 1000.00)
) AS v (CheckID, DayOffset, PayMinutes, PaymentType, Amount);

/* ---------------------------------------------------------------------
   2.8 TABLE.Status değerini örnek verilerdeki açık adisyonlarla eşitle.
       (Bu eşitlemeyi otomatik yapan tetikleyici daha sonra oluşturulur.)
   --------------------------------------------------------------------- */
UPDATE T
SET Status = CASE WHEN EXISTS (SELECT 1 FROM dbo.[CHECK] AS C
                               WHERE C.TableID = T.TableID AND C.Status = N'Open')
                  THEN N'Occupied' ELSE N'Empty' END
FROM dbo.[TABLE] AS T;

/* Örnek veri girişinden sonra kayıt sayıları */
SELECT 'CATEGORY' AS TableName, COUNT(*) AS RecordCount FROM dbo.CATEGORY
UNION ALL SELECT 'PRODUCT',      COUNT(*) FROM dbo.PRODUCT
UNION ALL SELECT 'WAITER',       COUNT(*) FROM dbo.WAITER
UNION ALL SELECT 'TABLE',        COUNT(*) FROM dbo.[TABLE]
UNION ALL SELECT 'CHECK',        COUNT(*) FROM dbo.[CHECK]
UNION ALL SELECT 'CHECK_DETAIL', COUNT(*) FROM dbo.CHECK_DETAIL
UNION ALL SELECT 'PAYMENT',      COUNT(*) FROM dbo.PAYMENT;
GO

/* =====================================================================
   3.1 KISIT TESTLERİ (negatif testler - hiçbir satır değişmez)
   Her test bir kısıtı ihlal etmeye çalışır; SQL Server bunu reddeder.
   ===================================================================== */

/* T1: UQ_TABLE_Number - iki masa aynı masa numarasına sahip olamaz */
BEGIN TRY
    INSERT INTO dbo.[TABLE] (TableNumber, Capacity, Location)
    VALUES (1, 2, N'Indoor');
    PRINT N'BEKLENMEYEN: yinelenen masa numarası kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (UQ_TABLE_Number): ' + ERROR_MESSAGE();
END CATCH;

/* T2: CK_TABLE_Capacity - kapasite 1 ile 20 arasında olmalıdır */
BEGIN TRY
    INSERT INTO dbo.[TABLE] (TableNumber, Capacity, Location)
    VALUES (11, 25, N'Indoor');
    PRINT N'BEKLENMEYEN: kapasite 25 kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_TABLE_Capacity): ' + ERROR_MESSAGE();
END CATCH;

/* T3: CK_TABLE_Status - yalnızca Empty veya Occupied izin verilir */
BEGIN TRY
    UPDATE dbo.[TABLE] SET Status = N'Reserved' WHERE TableID = 1;
    PRINT N'BEKLENMEYEN: geçersiz masa durumu kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_TABLE_Status): ' + ERROR_MESSAGE();
END CATCH;

/* T4: CK_PRODUCT_UnitPrice - ürün fiyatı sıfırdan büyük olmalıdır */
BEGIN TRY
    INSERT INTO dbo.PRODUCT (CategoryID, ProductName, UnitPrice)
    VALUES (1, N'Test Ürünü', 0.00);
    PRINT N'BEKLENMEYEN: sıfır ürün fiyatı kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_PRODUCT_UnitPrice): ' + ERROR_MESSAGE();
END CATCH;

/* T5: CK_CHECK_Times - adisyon açılışından önce kapatılamaz */
BEGIN TRY
    INSERT INTO dbo.[CHECK] (TableID, WaiterID, GuestCount, OpenTime, CloseTime, Status)
    VALUES (3, 1, 2, DATEADD(MINUTE, -30, SYSDATETIME()),
                      DATEADD(MINUTE, -40, SYSDATETIME()), N'Closed');
    PRINT N'BEKLENMEYEN: negatif adisyon süresi kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_CHECK_Times): ' + ERROR_MESSAGE();
END CATCH;

/* T6: CK_CHECK_GuestCount - misafir sayısı en az 1 olmalıdır */
BEGIN TRY
    INSERT INTO dbo.[CHECK] (TableID, WaiterID, GuestCount, OpenTime, Status)
    VALUES (3, 1, 0, SYSDATETIME(), N'Open');
    PRINT N'BEKLENMEYEN: misafir sayısı 0 kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_CHECK_GuestCount): ' + ERROR_MESSAGE();
END CATCH;

/* T8: CK_PAYMENT_Type - yalnızca Cash veya Card izin verilir */
BEGIN TRY
    INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
    VALUES (1, N'Cheque', 10.00, SYSDATETIME());
    PRINT N'BEKLENMEYEN: Cheque ödeme türü kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen kısıt hatası (CK_PAYMENT_Type): ' + ERROR_MESSAGE();
END CATCH;

/* T9: PK_CHECK_DETAIL - ürün 8 zaten adisyon 1 içinde mevcut */
BEGIN TRY
    INSERT INTO dbo.CHECK_DETAIL (CheckID, ProductID, Quantity, UnitPrice, AddedAt)
    VALUES (1, 8, 1, 95.00, SYSDATETIME());
    PRINT N'BEKLENMEYEN: yinelenen (CheckID, ProductID) kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen birincil anahtar hatası (PK_CHECK_DETAIL): ' + ERROR_MESSAGE();
END CATCH;
GO

/* =====================================================================
   3.2 VERİ İŞLEME (INSERT / UPDATE / DELETE)
   ===================================================================== */

/* ---------------------------------------------------------------------
   3.2.1 INSERT : menüye yeni bir ürün ekleme
   --------------------------------------------------------------------- */
INSERT INTO dbo.PRODUCT (CategoryID, ProductName, UnitPrice, IsActive)
VALUES (10, N'Filtre Kahve', 80.00, 1);

SELECT ProductID, ProductName, UnitPrice, IsActive
FROM dbo.PRODUCT
WHERE ProductName = N'Filtre Kahve';

/* ---------------------------------------------------------------------
   3.2.2 UPDATE : yeni eklenen ürünün fiyatını değiştirme
   --------------------------------------------------------------------- */
UPDATE dbo.PRODUCT
SET UnitPrice = 85.00
WHERE ProductName = N'Filtre Kahve';

SELECT ProductID, ProductName, UnitPrice
FROM dbo.PRODUCT
WHERE ProductName = N'Filtre Kahve';

/* ---------------------------------------------------------------------
   3.2.3 DELETE : yeni eklenen ürünü silme (sipariş satırı yok)
   --------------------------------------------------------------------- */
DELETE FROM dbo.PRODUCT
WHERE ProductName = N'Filtre Kahve';

SELECT COUNT(*) AS ProductCountAfterDelete FROM dbo.PRODUCT;

/* ---------------------------------------------------------------------
   3.2.4 Referans bütünlüğü testi: CHECK_DETAIL tarafından referans
       verilen bir ürün silinemez (FK_CHECK_DETAIL_PRODUCT).
   --------------------------------------------------------------------- */
BEGIN TRY
    DELETE FROM dbo.PRODUCT WHERE ProductName = N'Çay';
    PRINT N'BEKLENMEYEN: referans verilen ürün silindi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen yabancı anahtar hatası: ' + ERROR_MESSAGE();
END CATCH;

/* ---------------------------------------------------------------------
   3.2.5 UPDATE : Latte ürününün güncel liste fiyatını 85.00'ten 90.00'a
       yükselt. Mevcut sipariş satırları CHECK_DETAIL içinde saklanan
       fiyat anlık görüntüsünü korur.
   --------------------------------------------------------------------- */
UPDATE dbo.PRODUCT
SET UnitPrice = 90.00
WHERE ProductName = N'Latte';

SELECT P.ProductName, P.UnitPrice AS CurrentMenuPrice,
       D.CheckID, D.Quantity, D.UnitPrice AS PriceAtOrderTime
FROM dbo.PRODUCT AS P
JOIN dbo.CHECK_DETAIL AS D ON D.ProductID = P.ProductID
WHERE P.ProductName = N'Latte'
ORDER BY D.CheckID;

/* ---------------------------------------------------------------------
   3.2.6 DELETE : masa 5'teki müşteri açık adisyon 13'ten bir salatayı
       iptal eder. Güncel hesap toplamı silme öncesi ve sonrasında gösterilir.
   --------------------------------------------------------------------- */
SELECT C.CheckID, CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS TotalBeforeDelete
FROM dbo.[CHECK] AS C
JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
WHERE C.CheckID = 13
GROUP BY C.CheckID;

DELETE FROM dbo.CHECK_DETAIL
WHERE CheckID = 13 AND ProductID = 17;

SELECT C.CheckID, CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS TotalAfterDelete
FROM dbo.[CHECK] AS C
JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
WHERE C.CheckID = 13
GROUP BY C.CheckID;
GO

/* =====================================================================
   4. SORGULAR
   ===================================================================== */

/* ---------------------------------------------------------------------
   Q1: Günün en çok satan ürünleri (bugün kapatılan adisyonlar),
       satılan adede göre ilk 5.
   --------------------------------------------------------------------- */
SELECT TOP (5)
       P.ProductName,
       CAT.CategoryName,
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
GO

/* ---------------------------------------------------------------------
   Q2: Garsona göre ciro (kapatılmış adisyonlar). LEFT JOIN, henüz
       kapatılmış adisyonu olmayan garsonları sıfır ciro ile korur.
   --------------------------------------------------------------------- */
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
GO

/* ---------------------------------------------------------------------
   Q3: Güncel olarak açık masalar ve güncel hesap toplamları. LEFT JOIN,
       henüz kalemi olmayan açık adisyonu (güncel toplam 0) gösterir.
   --------------------------------------------------------------------- */
SELECT T.TableNumber,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       C.GuestCount,
       FORMAT(C.OpenTime, N'HH:mm') AS OpenedAt,
       DATEDIFF(MINUTE, C.OpenTime, SYSDATETIME()) AS MinutesOpen,
       COUNT(D.ProductID) AS ItemLines,
       COALESCE(SUM(D.Quantity), 0) AS TotalItems,
       CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2)) AS RunningTotal
FROM dbo.[CHECK] AS C
JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
LEFT JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
WHERE C.Status = N'Open'
GROUP BY T.TableNumber, W.FirstName, W.LastName, C.GuestCount, C.OpenTime
ORDER BY T.TableNumber;
GO

/* ---------------------------------------------------------------------
   Q4: Boş / dolu masaların sayısı ve yüzdesi.
   --------------------------------------------------------------------- */
SELECT T.Status,
       COUNT(*) AS TableCount,
       CAST(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM dbo.[TABLE]) AS decimal(5, 2)) AS Percentage
FROM dbo.[TABLE] AS T
GROUP BY T.Status
ORDER BY T.Status;
GO

/* ---------------------------------------------------------------------
   Q5: Henüz hiç adisyon kapatmamış garsonlar (LEFT JOIN ... IS NULL).
   --------------------------------------------------------------------- */
SELECT W.WaiterID,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       W.Phone,
       W.HireDate
FROM dbo.WAITER AS W
LEFT JOIN dbo.[CHECK] AS C
       ON C.WaiterID = W.WaiterID AND C.Status = N'Closed'
WHERE C.CheckID IS NULL
ORDER BY W.WaiterID;
GO

/* ---------------------------------------------------------------------
   Q6: Hiç sipariş edilmemiş ürünler (LEFT JOIN ... IS NULL).
   --------------------------------------------------------------------- */
SELECT P.ProductID,
       P.ProductName,
       CAT.CategoryName,
       P.UnitPrice,
       P.IsActive
FROM dbo.PRODUCT AS P
JOIN dbo.CATEGORY AS CAT ON CAT.CategoryID = P.CategoryID
LEFT JOIN dbo.CHECK_DETAIL AS D ON D.ProductID = P.ProductID
WHERE D.ProductID IS NULL
ORDER BY CAT.CategoryName, P.ProductName;
GO

/* ---------------------------------------------------------------------
   Q7: Ödeme yöntemi dağılımı: ödeme sayısı, ödenen adisyon sayısı,
       toplam tutar ve tahsil edilen toplam paranın payı.
   --------------------------------------------------------------------- */
SELECT P.PaymentType,
       COUNT(*) AS PaymentCount,
       COUNT(DISTINCT P.CheckID) AS ChecksPaid,
       CAST(SUM(P.Amount) AS decimal(12, 2)) AS TotalAmount,
       CAST(SUM(P.Amount) * 100.0 / (SELECT SUM(Amount) FROM dbo.PAYMENT) AS decimal(5, 2)) AS SharePercent
FROM dbo.PAYMENT AS P
GROUP BY P.PaymentType
ORDER BY TotalAmount DESC;
GO

/* ---------------------------------------------------------------------
   Q8: Hesap toplamı, kapatılmış adisyonların ortalama hesap toplamının
       üzerinde olan kapatılmış adisyonlar (HAVING içinde alt sorgu).
   --------------------------------------------------------------------- */
SELECT C.CheckID,
       T.TableNumber,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       CAST(C.CloseTime AS date) AS SaleDate,
       CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS BillTotal
FROM dbo.[CHECK] AS C
JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
WHERE C.Status = N'Closed'
GROUP BY C.CheckID, T.TableNumber, W.FirstName, W.LastName, C.CloseTime
HAVING SUM(D.Quantity * D.UnitPrice) > (
    SELECT AVG(CheckTotal)
    FROM (
        SELECT SUM(D2.Quantity * D2.UnitPrice) AS CheckTotal
        FROM dbo.[CHECK] AS C2
        JOIN dbo.CHECK_DETAIL AS D2 ON D2.CheckID = C2.CheckID
        WHERE C2.Status = N'Closed'
        GROUP BY C2.CheckID
    ) AS AvgSource
)
ORDER BY BillTotal DESC;
GO

/* ---------------------------------------------------------------------
   Q9: Toplam cirosu, kapatılmış adisyonu olan garsonların ortalama
       cirosunun üzerinde olan garsonlar (HAVING içinde alt sorgu).
   --------------------------------------------------------------------- */
SELECT W.WaiterID,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS TotalRevenue
FROM dbo.WAITER AS W
JOIN dbo.[CHECK] AS C ON C.WaiterID = W.WaiterID AND C.Status = N'Closed'
JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
GROUP BY W.WaiterID, W.FirstName, W.LastName
HAVING SUM(D.Quantity * D.UnitPrice) > (
    SELECT AVG(WaiterTotal)
    FROM (
        SELECT SUM(D2.Quantity * D2.UnitPrice) AS WaiterTotal
        FROM dbo.WAITER AS W2
        JOIN dbo.[CHECK] AS C2 ON C2.WaiterID = W2.WaiterID AND C2.Status = N'Closed'
        JOIN dbo.CHECK_DETAIL AS D2 ON D2.CheckID = C2.CheckID
        GROUP BY W2.WaiterID
    ) AS AvgWaiter
)
ORDER BY TotalRevenue DESC;
GO

/* ---------------------------------------------------------------------
   Q10: Kapatılmış adisyonlar için kategori bazında satışlar; yalnızca
        en az 500.00 ciro üreten kategoriler (GROUP BY ... HAVING).
   --------------------------------------------------------------------- */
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
GO

/* ---------------------------------------------------------------------
   Q11: Son 7 günün her biri için ciro ve kapatılmış adisyon sayısı.
        Bir CTE takvimi oluşturur; böylece satış olmayan günler de görünür.
   --------------------------------------------------------------------- */
WITH Last7Days AS (
    SELECT CAST(DATEADD(DAY, -d.n, CAST(GETDATE() AS date)) AS date) AS SaleDate
    FROM (VALUES (0), (1), (2), (3), (4), (5), (6)) AS d(n)
)
SELECT D.SaleDate,
       FORMAT(D.SaleDate, N'ddd', N'tr-TR') AS DayName,
       COUNT(DISTINCT C.CheckID) AS ClosedChecks,
       CAST(COALESCE(SUM(CD.Quantity * CD.UnitPrice), 0) AS decimal(12, 2)) AS Revenue
FROM Last7Days AS D
LEFT JOIN dbo.[CHECK] AS C
       ON CAST(C.CloseTime AS date) = D.SaleDate AND C.Status = N'Closed'
LEFT JOIN dbo.CHECK_DETAIL AS CD ON CD.CheckID = C.CheckID
GROUP BY D.SaleDate
ORDER BY D.SaleDate DESC;
GO

/* ---------------------------------------------------------------------
   Q12: Birden fazla taksitle ödenen kapatılmış adisyonlar (parçalı
        ödeme); nakit ve kart kısımları ayrı ayrı gösterilir.
   --------------------------------------------------------------------- */
SELECT C.CheckID,
       T.TableNumber,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       COUNT(P.PaymentID) AS PaymentCount,
       CAST(SUM(CASE WHEN P.PaymentType = N'Cash' THEN P.Amount ELSE 0 END) AS decimal(12, 2)) AS CashAmount,
       CAST(SUM(CASE WHEN P.PaymentType = N'Card' THEN P.Amount ELSE 0 END) AS decimal(12, 2)) AS CardAmount,
       CAST(SUM(P.Amount) AS decimal(12, 2)) AS TotalPaid
FROM dbo.[CHECK] AS C
JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
JOIN dbo.PAYMENT AS P ON P.CheckID = C.CheckID
WHERE C.Status = N'Closed'
GROUP BY C.CheckID, T.TableNumber, W.FirstName, W.LastName
HAVING COUNT(P.PaymentID) > 1
ORDER BY C.CheckID;
GO

/* =====================================================================
   5. GÖRÜNÜMLER VE DİZİNLER
   ===================================================================== */

/* ---------------------------------------------------------------------
   5.1 View : arayüz için masa durum listesi. Arayüz, Status = N'Empty'
       olan satırı yeşil, N'Occupied' olan satırı kırmızı gösterir.
   --------------------------------------------------------------------- */
CREATE VIEW dbo.vw_TableStatus AS
SELECT T.TableID,
       T.TableNumber,
       T.Capacity,
       T.Location,
       T.Status,
       C.CheckID AS OpenCheckID,
       C.WaiterID,
       C.GuestCount,
       C.OpenTime
FROM dbo.[TABLE] AS T
LEFT JOIN dbo.[CHECK] AS C
       ON C.TableID = T.TableID AND C.Status = N'Open';
GO

/* ---------------------------------------------------------------------
   5.2 View : açık adisyonlar ve güncel hesap toplamları
   --------------------------------------------------------------------- */
CREATE VIEW dbo.vw_OpenTableSummary AS
SELECT C.CheckID,
       T.TableNumber,
       T.Capacity,
       C.GuestCount,
       C.WaiterID,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       C.OpenTime,
       DATEDIFF(MINUTE, C.OpenTime, SYSDATETIME()) AS MinutesOpen,
       COUNT(D.ProductID) AS ItemLines,
       COALESCE(SUM(D.Quantity), 0) AS TotalItems,
       CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2)) AS RunningTotal
FROM dbo.[CHECK] AS C
JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
JOIN dbo.WAITER AS W ON W.WaiterID = C.WaiterID
LEFT JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
WHERE C.Status = N'Open'
GROUP BY C.CheckID, T.TableNumber, T.Capacity, C.GuestCount,
         C.WaiterID, W.FirstName, W.LastName, C.OpenTime;
GO

/* ---------------------------------------------------------------------
   5.3 View : günlük ürün satışları (satış günü başına ürün başına bir satır)
   --------------------------------------------------------------------- */
CREATE VIEW dbo.vw_DailyProductSales AS
SELECT CAST(C.CloseTime AS date) AS SaleDate,
       P.ProductID,
       P.ProductName,
       CAT.CategoryName,
       SUM(D.Quantity) AS QuantitySold,
       CAST(SUM(D.Quantity * D.UnitPrice) AS decimal(12, 2)) AS Revenue
FROM dbo.[CHECK] AS C
JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
JOIN dbo.PRODUCT AS P ON P.ProductID = D.ProductID
JOIN dbo.CATEGORY AS CAT ON CAT.CategoryID = P.CategoryID
WHERE C.Status = N'Closed'
GROUP BY CAST(C.CloseTime AS date), P.ProductID, P.ProductName, CAT.CategoryName;
GO

/* ---------------------------------------------------------------------
   5.4 View : garsona göre ciro (cirosu sıfır olan garsonlar dâhil)
   --------------------------------------------------------------------- */
CREATE VIEW dbo.vw_WaiterRevenue AS
SELECT W.WaiterID,
       W.FirstName + N' ' + W.LastName AS WaiterName,
       COUNT(DISTINCT C.CheckID) AS ClosedChecks,
       CAST(COALESCE(SUM(D.Quantity * D.UnitPrice), 0) AS decimal(12, 2)) AS TotalRevenue
FROM dbo.WAITER AS W
LEFT JOIN dbo.[CHECK] AS C
       ON C.WaiterID = W.WaiterID AND C.Status = N'Closed'
LEFT JOIN dbo.CHECK_DETAIL AS D ON D.CheckID = C.CheckID
GROUP BY W.WaiterID, W.FirstName, W.LastName;
GO

/* ---------------------------------------------------------------------
   5.5 Dizinler
   --------------------------------------------------------------------- */

/* İş kuralı BR5: masa başına en fazla bir açık adisyon. */
CREATE UNIQUE NONCLUSTERED INDEX UX_CHECK_OneOpenPerTable
    ON dbo.[CHECK] (TableID)
    WHERE Status = N'Open';
GO

/* Günlük satış ve garsona göre ciro raporları Status ve CloseTime üzerinde filtreler. */
CREATE NONCLUSTERED INDEX IX_CHECK_Status_CloseTime
    ON dbo.[CHECK] (Status, CloseTime)
    INCLUDE (TableID, WaiterID);
GO

/* Garsona göre ciro sorgusu için WAITER'dan CHECK'e birleştirmeler. */
CREATE NONCLUSTERED INDEX IX_CHECK_WaiterID
    ON dbo.[CHECK] (WaiterID)
    INCLUDE (Status, CloseTime);
GO

/* En çok satan ürünler ve kategori satışları için ürün tabanlı birleştirmeler. */
CREATE NONCLUSTERED INDEX IX_CHECK_DETAIL_ProductID
    ON dbo.CHECK_DETAIL (ProductID)
    INCLUDE (CheckID, Quantity, UnitPrice);
GO

/* Ödeme toplamları ve adisyon başına parçalı ödeme araması. */
CREATE NONCLUSTERED INDEX IX_PAYMENT_CheckID
    ON dbo.PAYMENT (CheckID)
    INCLUDE (PaymentType, Amount, PaidAt);
GO

/* Kısıt testi T7: UX_CHECK_OneOpenPerTable, masa 2 için ikinci açık adisyonu reddeder */
/* T7: UX_CHECK_OneOpenPerTable - masa 2'de zaten açık adisyon 12 var */
BEGIN TRY
    INSERT INTO dbo.[CHECK] (TableID, WaiterID, GuestCount, OpenTime, Status)
    VALUES (2, 1, 2, SYSDATETIME(), N'Open');
    PRINT N'BEKLENMEYEN: masa 2 için ikinci açık adisyon kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen dizin hatası (UX_CHECK_OneOpenPerTable): ' + ERROR_MESSAGE();
END CATCH;
GO

/* =====================================================================
   6. SAKLI YORDAMLAR, İŞLEV VE TETİKLEYİCİLER
   ===================================================================== */

/* ---------------------------------------------------------------------
   6.1 Skaler işlev : bir adisyonun güncel hesap toplamı
       (miktar x fiyat anlık görüntüsü toplamı). Toplamlar hiçbir yerde saklanmaz.
   --------------------------------------------------------------------- */
CREATE FUNCTION dbo.fn_GetCheckTotal (@CheckID int)
RETURNS decimal(12, 2)
AS
BEGIN
    DECLARE @Total decimal(12, 2);

    SELECT @Total = CAST(COALESCE(SUM(CAST(D.Quantity AS decimal(12, 2)) * D.UnitPrice), 0)
                         AS decimal(12, 2))
    FROM dbo.CHECK_DETAIL AS D
    WHERE D.CheckID = @CheckID;

    RETURN @Total;
END;
GO

/* ---------------------------------------------------------------------
   6.2 Tetikleyici : TABLE.Status değerini açık adisyonlarla eşit tutar.
       BR10 - açık adisyonu olan masa Occupied kalır, adisyon kapatılınca,
       iptal edilince veya silinince yeniden Empty olur.
   --------------------------------------------------------------------- */
CREATE TRIGGER dbo.TR_CHECK_SyncTableStatus
ON dbo.[CHECK]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE T
    SET Status = CASE WHEN EXISTS (SELECT 1 FROM dbo.[CHECK] AS C
                                   WHERE C.TableID = T.TableID AND C.Status = N'Open')
                      THEN N'Occupied' ELSE N'Empty' END
    FROM dbo.[TABLE] AS T
    WHERE T.TableID IN (SELECT TableID FROM inserted
                        UNION
                        SELECT TableID FROM deleted);
END;
GO

/* ---------------------------------------------------------------------
   6.3 Tetikleyici : kapatılmış veya iptal edilmiş adisyonun sipariş
       satırları salt okunurdur. BR9 - açık olmayan bir adisyona kalem
       eklenemez, değiştirilemez veya silinemez.
   --------------------------------------------------------------------- */
CREATE TRIGGER dbo.TR_CHECK_DETAIL_BlockClosed
ON dbo.CHECK_DETAIL
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS I
               JOIN dbo.[CHECK] AS C ON C.CheckID = I.CheckID
               WHERE C.Status <> N'Open')
       OR EXISTS (SELECT 1
                  FROM deleted AS D
                  JOIN dbo.[CHECK] AS C ON C.CheckID = D.CheckID
                  WHERE C.Status <> N'Open')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 52001, N'Kapatılmış veya iptal edilmiş adisyonun kalemleri eklenemez, güncellenemez veya silinemez', 1;
    END;
END;
GO

/* ---------------------------------------------------------------------
   6.4 Tetikleyici : her ödeme satırını doğrular.
       BR8 - ödeme yalnızca kapatılmış bir adisyon için kabul edilir ve
       bir adisyon için ödenen toplam, hesap toplamını aşamaz.
   --------------------------------------------------------------------- */
CREATE TRIGGER dbo.TR_PAYMENT_ValidatePayment
ON dbo.PAYMENT
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted AS I
               JOIN dbo.[CHECK] AS C ON C.CheckID = I.CheckID
               WHERE C.Status <> N'Closed')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 53001, N'Ödeme yalnızca kapatılmış adisyona kaydedilebilir', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted AS I
               WHERE (SELECT COALESCE(SUM(P.Amount), 0)
                      FROM dbo.PAYMENT AS P
                      WHERE P.CheckID = I.CheckID) > dbo.fn_GetCheckTotal(I.CheckID))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 53002, N'Bir adisyon için toplam ödeme, hesap toplamını aşamaz', 1;
    END;
END;
GO

/* ---------------------------------------------------------------------
   6.5 Saklı yordam : boş bir masada yeni adisyon açar.
       BR6 - masa mevcut ve Empty olmalı, garson aktif olmalıdır.
   --------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_OpenCheck
    @TableID    int,
    @WaiterID   int,
    @GuestCount tinyint = 1,
    @CheckID    int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.[TABLE] WITH (UPDLOCK, HOLDLOCK)
                       WHERE TableID = @TableID)
            THROW 51001, N'Masa bulunamadı', 1;

        IF EXISTS (SELECT 1 FROM dbo.[TABLE] WITH (UPDLOCK, HOLDLOCK)
                   WHERE TableID = @TableID AND Status = N'Occupied')
           OR EXISTS (SELECT 1 FROM dbo.[CHECK]
                      WHERE TableID = @TableID AND Status = N'Open')
            THROW 51002, N'Masa zaten dolu', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.WAITER
                       WHERE WaiterID = @WaiterID AND IsActive = 1)
            THROW 51003, N'Garson bulunamadı veya aktif değil', 1;

        IF @GuestCount < 1 OR @GuestCount > 30
            THROW 51004, N'Misafir sayısı 1 ile 30 arasında olmalıdır', 1;

        INSERT INTO dbo.[CHECK] (TableID, WaiterID, GuestCount, OpenTime, Status)
        VALUES (@TableID, @WaiterID, @GuestCount, SYSDATETIME(), N'Open');

        SET @CheckID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* ---------------------------------------------------------------------
   6.6 Saklı yordam : açık bir adisyona kalem ekler.
       BR7 - adisyon Open olmalı, ürün mevcut ve aktif olmalı,
       miktar geçerli olmalıdır; güncel PRODUCT fiyatı fiyat anlık
       görüntüsü olarak CHECK_DETAIL.UnitPrice sütununa kopyalanır.
   --------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_AddItemToCheck
    @CheckID   int,
    @ProductID int,
    @Quantity  smallint = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status nvarchar(10);
        DECLARE @Price  decimal(10, 2);
        DECLARE @Active bit;

        SELECT @Status = Status
        FROM dbo.[CHECK] WITH (UPDLOCK, HOLDLOCK)
        WHERE CheckID = @CheckID;

        IF @Status IS NULL
            THROW 51101, N'Adisyon bulunamadı', 1;

        IF @Status <> N'Open'
            THROW 51102, N'Kalem yalnızca açık adisyona eklenebilir', 1;

        IF @Quantity IS NULL OR @Quantity < 1 OR @Quantity > 100
            THROW 51103, N'Adet 1 ile 100 arasında olmalıdır', 1;

        SELECT @Price = UnitPrice, @Active = IsActive
        FROM dbo.PRODUCT
        WHERE ProductID = @ProductID;

        IF @Price IS NULL
            THROW 51104, N'Ürün bulunamadı', 1;

        IF @Active = 0
            THROW 51105, N'Ürün pasif olduğu için sipariş edilemez', 1;

        IF EXISTS (SELECT 1 FROM dbo.CHECK_DETAIL
                   WHERE CheckID = @CheckID AND ProductID = @ProductID)
        BEGIN
            UPDATE dbo.CHECK_DETAIL
            SET Quantity = Quantity + @Quantity
            WHERE CheckID = @CheckID AND ProductID = @ProductID;
        END
        ELSE
        BEGIN
            INSERT INTO dbo.CHECK_DETAIL (CheckID, ProductID, Quantity, UnitPrice, AddedAt)
            VALUES (@CheckID, @ProductID, @Quantity, @Price, SYSDATETIME());
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* ---------------------------------------------------------------------
   6.7 Saklı yordam : açık bir adisyonu kapatır ve hesabını hesaplar.
       BR7 - adisyonda en az bir kalem olmalı, kapanış zamanı açılış
       zamanından sonra olmalıdır. TABLE.Status tetikleyici tarafından
       yeniden Empty yapılır.
   --------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_CloseCheck
    @CheckID    int,
    @BillTotal  decimal(12, 2) OUTPUT,
    @CloseTime  datetime2(7) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @Status  nvarchar(10);
        DECLARE @OpenTime datetime2(7);

        SELECT @Status = Status, @OpenTime = OpenTime
        FROM dbo.[CHECK] WITH (UPDLOCK, HOLDLOCK)
        WHERE CheckID = @CheckID;

        IF @Status IS NULL
            THROW 51201, N'Adisyon bulunamadı', 1;

        IF @Status <> N'Open'
            THROW 51202, N'Yalnızca açık bir adisyon kapatılabilir', 1;

        SET @BillTotal = dbo.fn_GetCheckTotal(@CheckID);

        IF @BillTotal <= 0
            THROW 51203, N'Boş adisyon kapatılamaz', 1;

        DECLARE @EffectiveClose datetime2(7);

        IF @CloseTime IS NULL
        BEGIN
            SET @EffectiveClose = SYSDATETIME();
            IF @EffectiveClose <= @OpenTime
                SET @EffectiveClose = DATEADD(MILLISECOND, 1, @OpenTime);
        END
        ELSE
        BEGIN
            SET @EffectiveClose = @CloseTime;
            IF @EffectiveClose <= @OpenTime
                THROW 51204, N'Kapanış zamanı açılış zamanından sonra olmalıdır', 1;
        END;

        UPDATE dbo.[CHECK]
        SET Status = N'Closed', CloseTime = @EffectiveClose
        WHERE CheckID = @CheckID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* =====================================================================
   6.8 GÖSTERİMLER (tüm gösterimler geri alınır; böylece örnek veriler
       sonraki bölüm için değişmeden kalır)
   ===================================================================== */

/* İşlev kullanımı */
SELECT dbo.fn_GetCheckTotal(1)  AS Check1Total,
       dbo.fn_GetCheckTotal(13) AS Check13Total,
       dbo.fn_GetCheckTotal(14) AS Check14Total;
GO

/* TR_CHECK_SyncTableStatus : açık adisyon masayı Occupied yapar,
   adisyon kapatılınca masa yeniden Empty olur. */
BEGIN TRANSACTION;
DECLARE @TrigDemoCheckID int;
INSERT INTO dbo.[CHECK] (TableID, WaiterID, GuestCount, OpenTime, Status)
VALUES (3, 1, 2, DATEADD(SECOND, -10, SYSDATETIME()), N'Open');
SET @TrigDemoCheckID = SCOPE_IDENTITY();
SELECT TableNumber, Status AS StatusAfterOpen FROM dbo.[TABLE] WHERE TableID = 3;
UPDATE dbo.[CHECK] SET Status = N'Closed', CloseTime = SYSDATETIME()
WHERE CheckID = @TrigDemoCheckID;
SELECT TableNumber, Status AS StatusAfterClose FROM dbo.[TABLE] WHERE TableID = 3;
ROLLBACK TRANSACTION;
GO

/* TR_CHECK_DETAIL_BlockClosed : kapatılmış adisyon 1'e kalem ekleme başarısız olur. */
BEGIN TRY
    INSERT INTO dbo.CHECK_DETAIL (CheckID, ProductID, Quantity, UnitPrice, AddedAt)
    VALUES (1, 2, 1, 30.00, SYSDATETIME());
    PRINT N'BEKLENMEYEN: kapatılmış adisyona kalem eklendi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen tetikleyici hatası: ' + ERROR_MESSAGE();
END CATCH;
GO

/* usp_OpenCheck : boş masa 3'te başarılı */
BEGIN TRANSACTION;
DECLARE @OpenDemoCheckID int;
EXEC dbo.usp_OpenCheck @TableID = 3, @WaiterID = 1, @GuestCount = 2,
                       @CheckID = @OpenDemoCheckID OUTPUT;
SELECT @OpenDemoCheckID AS OpenedCheckID, T.TableNumber,
       T.Status AS TableStatus, C.Status AS CheckStatus
FROM dbo.[TABLE] AS T
JOIN dbo.[CHECK] AS C ON C.TableID = T.TableID
WHERE C.CheckID = @OpenDemoCheckID;
ROLLBACK TRANSACTION;
GO

/* usp_OpenCheck : ihlal - masa 2 zaten dolu (adisyon 12) */
DECLARE @FailCheckID int;
BEGIN TRY
    EXEC dbo.usp_OpenCheck @TableID = 2, @WaiterID = 1, @GuestCount = 2,
                           @CheckID = @FailCheckID OUTPUT;
    PRINT N'BEKLENMEYEN: dolu masada adisyon açıldı.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen saklı yordam hatası: ' + ERROR_MESSAGE();
END CATCH;
GO

/* usp_AddItemToCheck : başarılı, mevcut satırın birikmesi dâhil */
BEGIN TRANSACTION;
DECLARE @AddDemoCheckID int;
EXEC dbo.usp_OpenCheck @TableID = 3, @WaiterID = 1, @GuestCount = 2,
                       @CheckID = @AddDemoCheckID OUTPUT;
EXEC dbo.usp_AddItemToCheck @CheckID = @AddDemoCheckID, @ProductID = 1,  @Quantity = 2;
EXEC dbo.usp_AddItemToCheck @CheckID = @AddDemoCheckID, @ProductID = 1,  @Quantity = 3;
EXEC dbo.usp_AddItemToCheck @CheckID = @AddDemoCheckID, @ProductID = 20, @Quantity = 1;
SELECT D.CheckID, P.ProductName, D.Quantity, D.UnitPrice,
       CAST(D.Quantity * D.UnitPrice AS decimal(12, 2)) AS LineTotal
FROM dbo.CHECK_DETAIL AS D
JOIN dbo.PRODUCT AS P ON P.ProductID = D.ProductID
WHERE D.CheckID = @AddDemoCheckID
ORDER BY P.ProductName;
SELECT dbo.fn_GetCheckTotal(@AddDemoCheckID) AS RunningTotal;
ROLLBACK TRANSACTION;
GO

/* usp_AddItemToCheck : ihlaller - kapatılmış adisyon ve pasif ürün */
BEGIN TRY
    EXEC dbo.usp_AddItemToCheck @CheckID = 1, @ProductID = 1, @Quantity = 1;
    PRINT N'BEKLENMEYEN: kapatılmış adisyona kalem eklendi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen saklı yordam hatası (kapatılmış adisyon): ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC dbo.usp_AddItemToCheck @CheckID = 14, @ProductID = 26, @Quantity = 1;
    PRINT N'BEKLENMEYEN: pasif ürün sipariş edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen saklı yordam hatası (pasif ürün): ' + ERROR_MESSAGE();
END CATCH;
GO

/* usp_CloseCheck : iki kalemli bir adisyon üzerinde başarılı */
BEGIN TRANSACTION;
DECLARE @CloseDemoCheckID int;
DECLARE @CloseDemoTotal decimal(12, 2);
EXEC dbo.usp_OpenCheck @TableID = 3, @WaiterID = 1, @GuestCount = 2,
                       @CheckID = @CloseDemoCheckID OUTPUT;
EXEC dbo.usp_AddItemToCheck @CheckID = @CloseDemoCheckID, @ProductID = 12, @Quantity = 1;
EXEC dbo.usp_AddItemToCheck @CheckID = @CloseDemoCheckID, @ProductID = 4,  @Quantity = 2;
EXEC dbo.usp_CloseCheck @CheckID = @CloseDemoCheckID, @BillTotal = @CloseDemoTotal OUTPUT;
SELECT @CloseDemoCheckID AS CheckID, @CloseDemoTotal AS BillTotal,
       C.Status AS CheckStatus,
       CASE WHEN C.CloseTime IS NOT NULL THEN 1 ELSE 0 END AS HasCloseTime,
       T.Status AS TableStatus
FROM dbo.[CHECK] AS C
JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
WHERE C.CheckID = @CloseDemoCheckID;
ROLLBACK TRANSACTION;
GO

/* usp_CloseCheck : ihlaller - boş adisyon ve zaten kapatılmış adisyon */
BEGIN TRY
    DECLARE @EmptyTotal decimal(12, 2);
    EXEC dbo.usp_CloseCheck @CheckID = 14, @BillTotal = @EmptyTotal OUTPUT;
    PRINT N'BEKLENMEYEN: boş adisyon kapatıldı.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen saklı yordam hatası (boş adisyon): ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    DECLARE @ClosedTotal decimal(12, 2);
    EXEC dbo.usp_CloseCheck @CheckID = 1, @BillTotal = @ClosedTotal OUTPUT;
    PRINT N'BEKLENMEYEN: kapatılmış adisyon tekrar kapatıldı.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen saklı yordam hatası (zaten kapatılmış): ' + ERROR_MESSAGE();
END CATCH;
GO

/* TR_PAYMENT_ValidatePayment : başarılı - yeni kapatılmış adisyon için tam ödeme */
BEGIN TRANSACTION;
DECLARE @PayDemoCheckID int;
DECLARE @PayDemoTotal decimal(12, 2);
EXEC dbo.usp_OpenCheck @TableID = 3, @WaiterID = 1, @GuestCount = 2,
                       @CheckID = @PayDemoCheckID OUTPUT;
EXEC dbo.usp_AddItemToCheck @CheckID = @PayDemoCheckID, @ProductID = 1,  @Quantity = 2;
EXEC dbo.usp_AddItemToCheck @CheckID = @PayDemoCheckID, @ProductID = 20, @Quantity = 1;
EXEC dbo.usp_CloseCheck @CheckID = @PayDemoCheckID, @BillTotal = @PayDemoTotal OUTPUT;
INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
VALUES (@PayDemoCheckID, N'Card', @PayDemoTotal, SYSDATETIME());
SELECT @PayDemoCheckID AS CheckID, @PayDemoTotal AS BillTotal,
       PaymentType, Amount AS PaidAmount
FROM dbo.PAYMENT
WHERE CheckID = @PayDemoCheckID;
ROLLBACK TRANSACTION;
GO

/* TR_PAYMENT_ValidatePayment : ihlaller - fazla ödeme ve açık adisyona ödeme */
BEGIN TRY
    INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
    VALUES (1, N'Cash', 1.00, SYSDATETIME());
    PRINT N'BEKLENMEYEN: fazla ödeme kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen tetikleyici hatası (fazla ödeme): ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
    VALUES (12, N'Cash', 50.00, SYSDATETIME());
    PRINT N'BEKLENMEYEN: açık adisyon için ödeme kabul edildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen tetikleyici hatası (açık adisyon): ' + ERROR_MESSAGE();
END CATCH;
GO

/* =====================================================================
   7. GÜVENLİK, İŞLEM YÖNETİMİ VE YEDEKLEME/GERİ YÜKLEME
   ===================================================================== */

/* ---------------------------------------------------------------------
   7.1 Veritabanı rolleri ve kullanıcıları
       Kullanıcılar WITHOUT LOGIN ile oluşturulur; böylece betik herhangi
       bir SQL Server örneğinde çalışabilir. İzinleri test etmek için
       EXECUTE AS USER kullanılır. Üretim ortamında her kullanıcı bir
       sunucu oturum açma hesabına eşlenir.
   --------------------------------------------------------------------- */
CREATE ROLE db_waiter  AUTHORIZATION dbo;
CREATE ROLE db_report  AUTHORIZATION dbo;
CREATE ROLE db_manager AUTHORIZATION dbo;
GO

CREATE USER waiter_user  WITHOUT LOGIN;
CREATE USER report_user  WITHOUT LOGIN;
CREATE USER manager_user WITHOUT LOGIN;
GO

ALTER ROLE db_waiter  ADD MEMBER waiter_user;
ALTER ROLE db_report  ADD MEMBER report_user;
ALTER ROLE db_manager ADD MEMBER manager_user;
GO

/* Garson / kasiyer rolü: operasyonel verileri okur, üç saklı yordamı kullanır */
GRANT SELECT ON dbo.CATEGORY       TO db_waiter;
GRANT SELECT ON dbo.PRODUCT        TO db_waiter;
GRANT SELECT ON dbo.WAITER         TO db_waiter;
GRANT SELECT ON dbo.[TABLE]        TO db_waiter;
GRANT SELECT ON dbo.[CHECK]        TO db_waiter;
GRANT SELECT ON dbo.CHECK_DETAIL   TO db_waiter;
GRANT SELECT ON dbo.vw_TableStatus     TO db_waiter;
GRANT SELECT ON dbo.vw_OpenTableSummary TO db_waiter;
GRANT EXECUTE ON dbo.usp_OpenCheck     TO db_waiter;
GRANT EXECUTE ON dbo.usp_AddItemToCheck TO db_waiter;
GRANT EXECUTE ON dbo.usp_CloseCheck    TO db_waiter;

DENY DELETE ON dbo.[CHECK]      TO db_waiter;
DENY DELETE ON dbo.CHECK_DETAIL TO db_waiter;
DENY DELETE ON dbo.PAYMENT      TO db_waiter;
DENY UPDATE ON dbo.PRODUCT      TO db_waiter;
DENY SELECT ON dbo.PAYMENT      TO db_waiter;

/* Raporlama rolü: yalnızca raporlama görünümlerine salt okunur erişim */
GRANT SELECT ON dbo.vw_TableStatus       TO db_report;
GRANT SELECT ON dbo.vw_OpenTableSummary  TO db_report;
GRANT SELECT ON dbo.vw_DailyProductSales TO db_report;
GRANT SELECT ON dbo.vw_WaiterRevenue     TO db_report;
DENY SELECT ON dbo.PAYMENT               TO db_report;

/* Yönetici rolü: tam veri işleme ve saklı yordam çalıştırma yetkisi */
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO db_manager;
GRANT EXECUTE ON SCHEMA::dbo TO db_manager;
GO

/* ---------------------------------------------------------------------
   7.2 İzin testleri
   --------------------------------------------------------------------- */

/* İzinli: waiter_user masa durum görünümünü okur */
EXECUTE AS USER = N'waiter_user';
BEGIN TRY
    SELECT COUNT(*) AS VisibleTables FROM dbo.vw_TableStatus;
END TRY
BEGIN CATCH
    PRINT N'Beklenmeyen hata (waiter görünüm SELECT): ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

/* Yasak: waiter_user bir adisyonu silmeye çalışır (DENY DELETE) */
EXECUTE AS USER = N'waiter_user';
BEGIN TRY
    DELETE FROM dbo.[CHECK] WHERE CheckID = 1;
    PRINT N'BEKLENMEYEN: waiter_user bir adisyonu sildi.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen izin hatası (waiter DELETE CHECK): ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

/* İzinli: report_user garsona göre ciro görünümünü okur */
EXECUTE AS USER = N'report_user';
BEGIN TRY
    SELECT TOP (3) WaiterName, ClosedChecks, TotalRevenue
    FROM dbo.vw_WaiterRevenue
    ORDER BY TotalRevenue DESC;
END TRY
BEGIN CATCH
    PRINT N'Beklenmeyen hata (report görünüm SELECT): ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

/* Yasak: report_user PAYMENT tablosunu doğrudan okumaya çalışır (DENY SELECT) */
EXECUTE AS USER = N'report_user';
BEGIN TRY
    SELECT COUNT(*) AS PaymentRows FROM dbo.PAYMENT;
    PRINT N'BEKLENMEYEN: report_user dbo.PAYMENT tablosunu okudu.';
END TRY
BEGIN CATCH
    PRINT N'Beklenen izin hatası (report SELECT PAYMENT): ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

/* ---------------------------------------------------------------------
   7.3 İşlem yönetimi - COMMIT örneği
       Masa 3'te adisyon aç, iki çay ve bir cheesecake ekle, adisyonu
       kapat ve kart ödemesini tek atomik işlem olarak kaydet.
   --------------------------------------------------------------------- */
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @TxCheckID int;
    DECLARE @TxTotal   decimal(12, 2);

    EXEC dbo.usp_OpenCheck @TableID = 3, @WaiterID = 1, @GuestCount = 2,
                           @CheckID = @TxCheckID OUTPUT;
    EXEC dbo.usp_AddItemToCheck @CheckID = @TxCheckID, @ProductID = 1,  @Quantity = 2;
    EXEC dbo.usp_AddItemToCheck @CheckID = @TxCheckID, @ProductID = 20, @Quantity = 1;
    EXEC dbo.usp_CloseCheck    @CheckID = @TxCheckID, @BillTotal = @TxTotal OUTPUT;
    INSERT INTO dbo.PAYMENT (CheckID, PaymentType, Amount, PaidAt)
    VALUES (@TxCheckID, N'Card', @TxTotal, SYSDATETIME());

    COMMIT TRANSACTION;

    SELECT @TxCheckID AS NewCheckID, @TxTotal AS BillTotal, N'Committed' AS TransactionResult;

    SELECT C.CheckID, T.TableNumber, C.Status AS CheckStatus, T.Status AS TableStatus,
           (SELECT COUNT(*) FROM dbo.CHECK_DETAIL AS D WHERE D.CheckID = C.CheckID) AS ItemLines,
           (SELECT SUM(P.Amount) FROM dbo.PAYMENT AS P WHERE P.CheckID = C.CheckID) AS PaidAmount
    FROM dbo.[CHECK] AS C
    JOIN dbo.[TABLE] AS T ON T.TableID = C.TableID
    WHERE C.CheckID = @TxCheckID;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'İşlem başarısız oldu ve geri alındı: ' + ERROR_MESSAGE();
END CATCH;
GO

/* ---------------------------------------------------------------------
   7.4 İşlem yönetimi - ROLLBACK örneği
       Adisyon açmak ve pasif bir ürün sipariş etmek hiçbir değişiklik
       bırakmamalıdır: yeni adisyon ve masa durumu değişikliği geri alınır.
   --------------------------------------------------------------------- */
DECLARE @ChecksBefore int = (SELECT COUNT(*) FROM dbo.[CHECK]);

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @RbCheckID int;
    EXEC dbo.usp_OpenCheck @TableID = 6, @WaiterID = 1, @GuestCount = 2,
                           @CheckID = @RbCheckID OUTPUT;
    EXEC dbo.usp_AddItemToCheck @CheckID = @RbCheckID, @ProductID = 26, @Quantity = 1;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'Beklenen hata, işlem geri alındı: ' + ERROR_MESSAGE();
END CATCH;

SELECT @ChecksBefore AS ChecksBefore,
       (SELECT COUNT(*) FROM dbo.[CHECK]) AS ChecksAfter,
       (SELECT Status FROM dbo.[TABLE] WHERE TableID = 6) AS Table6Status;
GO

/* ---------------------------------------------------------------------
   7.5 Yedekleme ve geri yükleme
       Yedek klasörü örneğin varsayılan yedek yolundan alınır; LocalDB'de
       (bu özellik NULL olduğunda) bunun yerine herkese açık Belgeler
       klasörü kullanılır.
   --------------------------------------------------------------------- */
USE master;
GO

DECLARE @BackupDir nvarchar(4000) =
    CONVERT(nvarchar(4000), SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @BackupDir IS NULL OR @BackupDir = N''
    SET @BackupDir = N'C:\Users\Public\Documents\CafeCheckDB_Backup';
IF RIGHT(@BackupDir, 1) <> N'\'
    SET @BackupDir = @BackupDir + N'\';

DECLARE @BackupPath nvarchar(4000) = @BackupDir + N'CafeCheckDB_BMU1211.bak';

BEGIN TRY
    EXEC master.dbo.xp_create_subdir @BackupDir;
END TRY
BEGIN CATCH
    PRINT N'Yedek klasörü oluşturulamadı: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'Yedek dosyası: ' + @BackupPath;

BACKUP DATABASE [CafeCheckDB]
TO DISK = @BackupPath
WITH INIT, FORMAT, NAME = N'CafeCheckDB - BMU1211 Dönem Projesi';
GO

/* Veritabanını yedek dosyasından geri yükle */
USE master;
GO

DECLARE @BackupDir nvarchar(4000) =
    CONVERT(nvarchar(4000), SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @BackupDir IS NULL OR @BackupDir = N''
    SET @BackupDir = N'C:\Users\Public\Documents\CafeCheckDB_Backup';
IF RIGHT(@BackupDir, 1) <> N'\'
    SET @BackupDir = @BackupDir + N'\';

DECLARE @BackupPath nvarchar(4000) = @BackupDir + N'CafeCheckDB_BMU1211.bak';

ALTER DATABASE [CafeCheckDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
RESTORE DATABASE [CafeCheckDB] FROM DISK = @BackupPath WITH REPLACE;
ALTER DATABASE [CafeCheckDB] SET MULTI_USER;
GO

USE [CafeCheckDB];
GO

SELECT COUNT(*) AS ChecksAfterRestore FROM dbo.[CHECK];
SELECT COUNT(*) AS PaymentsAfterRestore FROM dbo.PAYMENT;
SELECT TOP (1) CheckID, Status, CloseTime FROM dbo.[CHECK] ORDER BY CheckID DESC;
GO
