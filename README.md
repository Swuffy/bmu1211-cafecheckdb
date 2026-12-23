# BMU1211 Veritabanı ve Yönetim – Dönem Projesi

## Kafe ve Restoran Online Adisyon / Hesap Sistemi (`CafeCheckDB`)

Bu klasör dönem projesinin tamamını içerir: T-SQL betiği, proje raporu (DOCX ve PDF) ve sunum (PPTX). Üç teslim dosyası da **00** yer tutucu takım numarasını kullanır; teslimden önce bunu kendi iki haneli takım numaranızla değiştirin (bkz. [Değiştirilecek yer tutucular](#değiştirilecek-yer-tutucular)).

---

## 1. Teslim dosyaları

| Dosya | Açıklama |
| --- | --- |
| `BMU1211_Takim00_Betik.sql` | Eksiksiz T-SQL betiği (7 bölüm, 1.608 satır). `CafeCheckDB` veritabanını sıfırdan oluşturur, örnek verileri yükler, DML gösterilerini, 12 sorguyu, görünümleri, dizinleri, saklı yordamları, işlevi, tetikleyicileri, güvenliği, işlem (transaction) ve yedekleme/geri yükleme gösterilerini çalıştırır. |
| `BMU1211_Takim00_Rapor.pdf` | Proje raporu, 86 sayfa, A4. Nihai teslim biçimi. |
| `BMU1211_Takim00_Rapor.docx` | Raporun düzenlenebilir kaynağı (aynı içerik, Word içindekiler alanı, canlı çapraz başvurular düz metin). |
| `BMU1211_Takim00_Sunum.pptx` | Sunum, 15 slayt, 16:9. |
| `README.md` | Bu dosya. |
| `build\` | Teslim dosyalarını üretmek için kullanılan oluşturucu betikler, kaynak parçaları ve kalite kontrol yardımcıları (teslimin parçası değildir). |

Teslim için üç dosyayı takım numaranızla yeniden adlandırın; örneğin 7. takım için:

- `BMU1211_Takim07_Betik.sql`
- `BMU1211_Takim07_Rapor.pdf`
- `BMU1211_Takim07_Sunum.pptx`

---

## 2. Değiştirilecek yer tutucular

Tüm kişisel bilgiler kurgusal yer tutuculardır. DOCX ve PPTX içinde `[` veya `00` araması yapıp aşağıdakileri değiştirin:

| Yer tutucu | Nerede |
| --- | --- |
| `Team 00 (Takım 00)` / `Team 00` / `Takım 00` | Rapor kapağı, beyan, içindekiler, altbilgiler; slayt 1, slayt altbilgileri; dosya adları; betik başlık yorumu |
| `[Student 1 Full Name]`, `[Student 2 Full Name]` | Rapor kapağı, beyan, Ek B; slayt 1 |
| `[Student Number]` | Rapor kapağı, beyan, Ek B |
| `[Instructor Full Name]` | Rapor kapağı; slayt 1 |
| `[Department / Programme]`, `[Faculty / University]` | Rapor kapağı; slayt 1 |
| `[DD Month YYYY]`, `[DD.MM.YYYY]` | Rapor kapağı, beyan, Ek B; slayt 1 |
| İmza hücreleri (boş) | Rapor beyanı ve Ek B (yazdırdıktan sonra imzalayın veya görsel ekleyin) |

Raporda ayrıca **Çizelge 1.3**'ü (takım üyeleri ve görev dağılımı) ve isimler ya da iş bölümü farklıysa **Ek B'deki katkı beyanını** güncelleyin.

Betik başlık yorumu ve Ek A'nın metni `BMU1211_Takim00_Betik.sql` dizesini içerir; dosyayı yeniden adlandırırsanız betikteki başlık yorumunu ve isterseniz raporun 1.5, 3.1 ve Ek A bölümlerinde geçen dosya adını da güncelleyin.

---

## 3. SQL betiğini çalıştırma

### Gereksinimler

- Microsoft SQL Server 2016 veya üzeri (filtreli dizinler, `STRING_AGG`, `DROP ... IF EXISTS` kullanılır). **SQL Server 2025 Express LocalDB (17.0)** üzerinde test edilmiştir.
- SQL Server Management Studio (SSMS) veya `sqlcmd`.
- Oturum açan hesap veritabanı oluşturup silebilmeli ve örnek yedek klasörünü okuyabilmelidir (LocalDB'de Windows kimlik doğrulaması gibi yerel yönetici / `sysadmin` bir oturum bu koşulu karşılar).

### Seçenek A – SSMS

1. `BMU1211_Takim00_Betik.sql` dosyasını SSMS'te açın (Dosya > Aç > Dosya).
2. Sorgu penceresinin sunucunuza Windows Kimlik Doğrulaması (veya bir `sysadmin` oturumu) ile bağlı olduğundan emin olun.
3. **F5** tuşuna basın (Çalıştır). Betik kullanıcı müdahalesi olmadan baştan sona çalışır.
4. Sonunda `CafeCheckDB` yedeğinden geri yüklenir, `MULTI_USER` moduna alınır ve kullanıma hazır olur. İletiler sekmesi izin testlerinin, COMMIT/ROLLBACK gösterisinin ve yedekleme/geri yükleme çıktısının sonuçlarını gösterir.

> **Uyarı:** Betik, veritabanı zaten varsa `DROP DATABASE CafeCheckDB` ile başlar. Mevcut bir `CafeCheckDB` veritabanına ihtiyacınız olan bir sunucuda çalıştırmayın.

### Seçenek B – sqlcmd

```bat
sqlcmd -S "(localdb)\MSSQLLocalDB" -E -f 65001 -b -I -i "BMU1211_Takim00_Betik.sql" -o "run_output.txt" -W -s "|"
```

- `-f 65001` gereklidir çünkü betik Türkçe karakterler (ç, ğ, ı, ö, ş, ü) içerir.
- `-b`, sqlcmd'nin hata durumunda sıfır dışı çıkış kodu döndürmesini sağlar; başarılı çalışma 0 çıkış kodu döndürür.
- `(localdb)\MSSQLLocalDB` yerine kendi örnek adınızı yazın (örneğin `localhost\SQLEXPRESS` veya `.`).

### Betiğin yaptıkları

| Bölüm | İçerik |
| --- | --- |
| 1 | `CafeCheckDB` veritabanını ve 7 tabloyu oluşturur: `CATEGORY`, `PRODUCT`, `WAITER`, `TABLE`, `CHECK`, `CHECK_DETAIL`, `PAYMENT`; adlandırılmış PK, FK, UNIQUE, CHECK ve DEFAULT kısıtlarıyla birlikte. |
| 2 | `GETDATE()`'e göre örnek veriler: 10 kategori, 26 ürün (1 pasif), 10 garson, 10 masa, 14 adisyon (11 kapalı, 3 açık), 53 sipariş satırı, 13 ödeme (2 parçalı ödeme). Ayrıca başlangıç `TABLE.Status` eşitlemesi (2.8) çalıştırılır. |
| 3.1 | Kısıt testleri T1–T9: her geçersiz satır ilgili kısıt tarafından reddedilir (hatalar 547, 2627, 2601). |
| 3.2 | DML örnekleri: `PRODUCT` üzerinde INSERT / UPDATE / DELETE, referans verilen bir ürünün silinmesinin reddedilmesi (FK hatası 547), geçmiş sipariş satırlarını değiştirmeyen fiyat güncellemesi ve açık bir adisyondan satır silme. |
| 4 | Q1–Q12 sorguları: günün en çok satan ürünleri, garsona göre ciro, açık masalar, masa durumu özeti, ürün fiyatları, pasif ürünler, ödeme dağılımı, en yüksek tutarlı adisyonlar, kategori cirosu, parçalı ödemeler vb. (join, LEFT JOIN, GROUP BY/HAVING, alt sorgular, dize ve tarih işlevleri). |
| 5 | 4 görünüm (`vw_TableStatus`, `vw_OpenTableSummary`, `vw_DailyProductSales`, `vw_WaiterRevenue`) ve filtreli benzersiz dizin `UX_CHECK_OneOpenPerTable` dâhil 5 kümelenmemiş dizin. |
| 6 | Skaler işlev `fn_GetCheckTotal`, tetikleyiciler `TR_CHECK_SyncTableStatus`, `TR_CHECK_DETAIL_BlockClosed`, `TR_PAYMENT_ValidatePayment`, saklı yordamlar `usp_OpenCheck`, `usp_AddItemToCheck`, `usp_CloseCheck` (`TRY/CATCH`, `XACT_ABORT`, kilitleme ipuçları ve 51xxx/52xxx/53xxx kullanıcı tanımlı hata numaralarıyla) ve ardından geri alınan gösteriler (6.8). |
| 7 | 7.1 `db_waiter`, `db_report`, `db_manager` rolleri ve `waiter_user`, `report_user`, `manager_user` (`WITHOUT LOGIN`) kullanıcıları ile `GRANT`/`DENY`; 7.2 `EXECUTE AS USER ... REVERT` ile izin testleri; 7.3 COMMIT işlemi; 7.4 ROLLBACK işlemi; 7.5 doğrulama sorgularıyla `BACKUP DATABASE` ve `RESTORE DATABASE`. |

### Yedekleme/geri yükleme notları

- Yedek, örneğin varsayılan yedek klasörüne (`SERVERPROPERTY('InstanceDefaultBackupPath')`) yazılır; LocalDB'de bu genellikle `C:\Users\<kullanıcı>\AppData\Local\Microsoft\Microsoft SQL Server Local DB\Instances\MSSQLLocalDB\` altındadır.
- Bu değer boşsa betik `C:\Users\Public\Documents\CafeCheckDB_Backup` klasörüne döner ve klasörü `xp_create_subdir` ile oluşturur.
- `RESTORE DATABASE ... WITH REPLACE` önce veritabanını `SINGLE_USER`, ardından yeniden `MULTI_USER` moduna alır. Başka bir oturum bağlı olduğu için geri yükleme başarısız olursa `CafeCheckDB` kullanan diğer sorgu pencerelerini kapatıp betiği yeniden çalıştırın.
- Tam bir çalıştırma sonrası veritabanının son durumu: 15 adisyon (COMMIT gösterisinin oluşturduğu ek adisyon 23 dâhil), 14 ödeme, `Latte` fiyatı 90.00, silinen salata satırı olmadan adisyon 13, masa 3 `Empty`.

---

## 4. Rapor ve sunum

### Rapor yapısı (86 sayfa)

Kapak (sayfa numarası yok) – Akademik Dürüstlük Beyanı – Özet – İçindekiler – 1 Giriş – 2 Veritabanı Tasarımı – 3 Uygulama – 4 Sorgu Sonuçları ve Tartışma – 5 Sonuç – Kaynaklar – Ek A (eksiksiz SQL betiği, olduğu gibi) – Ek B (değerlendirme ölçütleri kontrol listesi, katkı beyanı, imzalar) – Ek C (sunum taslağı).

- Biçimlendirme: A4, 2,5 cm kenar boşlukları, Times New Roman 12 pt, 1,5 satır aralığı, iki yana yaslı, Word Başlık stilleriyle numaralandırılmış başlıklar, otomatik içindekiler alanı, sayfa numaraları altta ortada (kapakta yok).
- 44 şekil ve 26 çizelge; tümü numaralandırılmış ve metinde anılmıştır.
- Bölüm 3 ve 4'teki tüm sonuç görselleri SQL Server üzerinde betiğin gerçek çalıştırmalarından alınmıştır (uydurma çıktı yoktur).

### Sunum (15 slayt)

1 Başlık – 2 Problem tanımı – 3 Kapsam ve amaçlar – 4 Gereksinimler ve iş kuralları – 5 Varlık-İlişki diyagramları – 6 İlişkisel şema ve normalleştirme – 7 Uygulamaya genel bakış – 8 Kısıt testleri ve DML – 9 Görünümler ve dizinler – 10 İşlev, tetikleyiciler ve saklı yordamlar – 11 Sorgu öne çıkanları (Q1, Q2) – 12 Güvenlik, işlemler ve yedekleme/geri yükleme – 13 Arayüz konsepti – 14 Sonuç, sınırlamalar ve gelecek çalışmalar – 15 Kaynaklar.

Slaytlarda gövde metni için Segoe UI, SQL tanımlayıcıları için Consolas kullanılır. Sunum bilgisayarında Segoe UI yoksa PowerPoint benzer bir sans-serif yazı tipiyle değiştirir; bu durumda slaytları bir kez kontrol edin.

### Teslim dosyalarını yeniden üretme (isteğe bağlı)

Her şey `D:\project\build\` içinden üretilir. Gerekli olanlar: Microsoft Word ve PowerPoint yüklü Windows, Python 3.14, `python-docx`, `python-pptx`, `pillow`, `pymupdf`, `pyodbc`, `matplotlib` ve `sqlcmd`.

```powershell
cd D:\project\build
py -3 -X utf8 report.py                                    # -> BMU1211_Takim00_Rapor.docx
powershell -NoProfile -ExecutionPolicy Bypass -File .\make_pdf.ps1   # içindekileri günceller, PDF dışa aktarır
py -3 -X utf8 presentation.py                              # -> BMU1211_Takim00_Sunum.pptx
py -3 -X utf8 qa_report.py                                 # sayfa sayısı, boş alan listesi, yer imleri
py -3 -X utf8 qa_text.py                                   # içindekiler/altyazı/artık biçimlendirme kontrolleri
```

- SQL betiği `build\parts\*.sql` parçalarından birleştirilir (yeniden birleştirme adımı için `build\patch_rename.py` dosyasına bakın). Raporun Ek A'sı `build\sql_source.py` tarafından betikten çıkarılır; böylece listeleme her zaman `.sql` dosyasıyla eşleşir.
- Sonuç görselleri şu dosyalardan gelir: `build\capture.py` (betiği `pyodbc` ile çalıştırır ve çıktıları `build\out\captured.json` dosyasına kaydeder), `build\render.py`, `build\make_combined.py` ve `build\diagrams.py`.
- PDF ve slayt PDF'i Word/PowerPoint COM üzerinden dışa aktarılır; Office yoksa DOCX ve PPTX dosyalarını elle açıp Farklı Kaydet / Dışa Aktar > PDF kullanın. Başlıkları düzenledikten sonra Word'de içindekiler alanını güncellemeyi (Başvurular > İçindekileri Güncelle) unutmayın.

---

## 5. Değerlendirme ölçütleri kapsamı (özet)

| Gereksinim | Nerede |
| --- | --- |
| M:N bağlantı tablosu dâhil >= 6 tablo | 7 tablo; `CHECK_DETAIL`, `CHECK`–`PRODUCT` (M:N) ilişkisini çözer |
| Tablo başına >= 10 örnek satır | 10 kategori, 26 ürün, 10 garson, 10 masa, 14 adisyon, 53 sipariş satırı, 13 ödeme |
| >= 10 sorgu, >= 4 çoklu tablo birleştirmesi, >= 1 LEFT JOIN | Q1–Q12 (Bölüm 4.1) |
| >= 2 GROUP BY / HAVING | Q1, Q2, Q3, Q8, Q10, Q11 |
| >= 2 alt sorgu | Q4, Q7 (`SELECT` listesinde skaler alt sorgular), Q8, Q9 (`HAVING` içinde alt sorgular) |
| >= 2 dize / tarih işlevi | Tarih: `GETDATE`, `SYSDATETIME`, `CAST(... AS date)`, `DATEADD`, `DATEDIFF`, `FORMAT`; dize: `LEN`, `LTRIM`, `RTRIM` (ayrıca sorgularda, görünümlerde ve kısıtlarda `COALESCE`, `CAST`, `+` ile CONCAT tarzı birleştirme) |
| INSERT / UPDATE / DELETE | Betik 3.2. bölüm (rapor Bölüm 3.5) |
| >= 2 görünüm, >= 1 dizin, >= 2 saklı yordam, >= 1 kullanıcı tanımlı işlev, >= 1 tetikleyici | 4 görünüm, 5 dizin, 3 saklı yordam, 1 işlev, 3 tetikleyici |
| Rol + kullanıcı, GRANT/DENY | 3 rol, 3 kullanıcı, testlerle GRANT/DENY (betik 7.1–7.2, rapor Bölüm 3.9.1) |
| BEGIN TRAN – COMMIT / ROLLBACK | Betik 7.3–7.4 (rapor Bölüm 3.9.2) |
| Yedekleme + geri yükleme | Betik 7.5 (rapor Bölüm 3.9.3) |
| Betiğin boş bir sunucuda baştan sona çalışması | `sqlcmd` ile doğrulandı, çıkış kodu 0 |

Ders değerlendirme ölçütlerine tam eşleme raporun **Çizelge 4.2**'si ve Ek B'deki **Çizelge B.1**'idir.

---

## 6. Web uygulaması (Flask + pyodbc)

Aynı `CafeCheckDB` veritabanına bağlanan hafif, tarayıcı tabanlı bir arayüz. Bilinçli olarak ince tutulmuştur – her okuma proje görünümleri ve işlevleri üzerinden, her yazma proje saklı yordamları ve tetikleyicileri üzerinden yapılır.

### Özellikler

| Sayfa | Yol | Ne yapar |
| --- | --- | --- |
| **Masa Durumu (Gösterge Paneli)** | `/` | `vw_TableStatus` + `vw_OpenTableSummary` görünümlerinden canlı salon görünümü. KPI'lar: dolu/boş masa sayısı, açık adisyon sayısı, bugünkü ciro (yalnızca kapalı adisyonlar), bekleyen bakiye. **Boş** bir masaya tıklayın → adisyon açma penceresi (`usp_OpenCheck`). **Dolu** bir masaya tıklayın → adisyonuna gidin. |
| **Adisyon detayı** | `/checks/<id>` | Eksiksiz adisyon görünümü: durum etiketi, üst bilgi (masa, garson, misafir sayısı, saatler), `fn_GetCheckTotal` ile çalışan/nihai hesap, sipariş kalemleri tablosu. **Açık** ise: her satır için *Sil* düğmeleri, **Ürün ekle** paneli (kategoriye göre gruplanmış ürün açılır listesi, canlı filtre, 1–100 adet, `usp_AddItemToCheck` çağrılır), **Adisyonu kapat** düğmesi (`usp_CloseCheck`). **Kapalı** ise: ödeme paneli (Nakit / Kart seçim denetimi, varsayılan/en fazla = kalan bakiye, tetikleyici doğrulamalı `PAYMENT` kaydı), ödeme geçmişi. **İptal** ise: salt okunur. |
| **Adisyonlar** | `/checks` | Tüm adisyonlar, en yeniden eskiye, Hepsi / Açık / Kapalı / İptal filtre sekmeleri ve sayılarıyla. Sütunlar: adisyon bağlantısı, masa, garson, misafir sayısı, açılış/kapanış, durum etiketi, hesap toplamı, ödenen, bakiye (kapalı adisyonlar için "X TL borç" veya "Ödendi"). |
| **Raporlar** | `/reports` | Analitik sorguların canlı çalıştırılması (Q1, Q2, Q7, Q10, Q11) ile KPI'lar ve açık adisyonlar tablosu. Ürün satışları, garson payı, ödeme yöntemi dağılımı, kategori cirosu ve 7 günlük eğilim (bugün vurgulanır) için CSS çubuk grafikleri. |
| **Sağlık** | `/healthz` | JSON `{status:"ok", DatabaseName, ServerName, Checks, Tables}` veya hatayla `503`. |

### Ekran görüntüleri

| Masa Durumu | Adisyon açma penceresi | Açık adisyon detayı |
| --- | --- | --- |
| ![Masa Durumu](docs/screenshots/01-dashboard.png) | ![Adisyon açma penceresi](docs/screenshots/02-open-check-dialog.png) | ![Açık adisyon](docs/screenshots/03-check-open.png) |

| Kapatılmış ve ödenmiş adisyon | Adisyonlar | Raporlar |
| --- | --- | --- |
| ![Kapatılmış adisyon](docs/screenshots/04-check-closed-paid.png) | ![Adisyonlar](docs/screenshots/05-checks.png) | ![Raporlar](docs/screenshots/06-reports.png) |

### Gereksinimler

- Python 3.10+ (3.13/3.14 üzerinde test edildi)
- Microsoft ODBC Driver 17 veya 18 for SQL Server (uygulama kurulu en iyi sürücüyü otomatik seçer)
- `CafeCheckDB` veritabanının bulunduğu SQL Server örneğine erişim (varsayılan: LocalDB `(localdb)\MSSQLLocalDB`)
- `pip install -r requirements.txt` (`Flask>=3.0`, `pyodbc>=5.0` kurar)

### Çalıştırma

```bat
cd D:\project
pip install -r requirements.txt
py -3 app\app.py
```

Ardından tarayıcınızda **http://127.0.0.1:5000/** adresini açın.

> **Not:** Windows'ta `python` komutu eski bir Python 2.7 sürümüne işaret edebilir. Bu proje Python 3 gerektirir; komutları `py -3` ile çalıştırın.

Sunucuyu başlatmadan komut satırından bağlantı kontrolü:

```bat
py -3 app\app.py --check
```

### Yapılandırma (ortam değişkenleri)

| Değişken | Varsayılan | Amaç |
| --- | --- | --- |
| `CAFECHECK_CONN` | *(aşağıdaki parçalardan oluşturulur)* | Tam ODBC bağlantı dizesi; tanımlıysa diğerleri yok sayılır. |
| `CAFECHECK_DRIVER` | Otomatik algılanır (ODBC Driver 18/17 tercih edilir) | `pyodbc.drivers()` listesindeki ODBC sürücü adı, aynen yazılmalıdır. |
| `CAFECHECK_SERVER` | `(localdb)\MSSQLLocalDB` | SQL Server örneği. |
| `CAFECHECK_DB` | `CafeCheckDB` | Veritabanı adı. |
| `HOST` | `127.0.0.1` | Geliştirme sunucusunun bağlanacağı adres. |
| `PORT` | `5000` | Geliştirme sunucusunun portu. |
| `CAFECHECK_SECRET` | `cafecheckdb-local-development-key` | Flask oturum anahtarı. |

SQL kimlik doğrulamalı adlandırılmış bir örnek için örnek:

```bat
set CAFECHECK_CONN=DRIVER={ODBC Driver 18 for SQL Server};SERVER=localhost\SQLEXPRESS;DATABASE=CafeCheckDB;UID=app_user;PWD=secret;TrustServerCertificate=yes;APP=CafeCheckDB Web;
py -3 app\app.py
```

### Tanıtım akışı (`BMU1211_Takim00_Betik.sql` çalıştırıldıktan sonraki standart veritabanı durumuyla)

1. Gösterge paneli 7 Boş / 3 Dolu masa gösterir (Masa 2, 5, 9 sırasıyla 12, 13, 14 numaralı adisyonlarla dolu). Bugünkü ciro 4,490.00 TL (8 kapalı adisyon).
2. **Masa 1 (Boş)** kartına tıklayın → pencere → **Mehmet Aydın**'ı seçin, 3 misafir → *Adisyon aç* → yeni adisyona yönlendirilirsiniz (örneğin #25); masa 1 artık Dolu ve çalışan hesap 0.00 TL.
3. *Ürün ekle*: filtreye "çay" yazın, **Çay**'ı seçin, adet 3 → *Adisyona ekle* (`usp_AddItemToCheck` çağrılır, adet birikir, fiyat anlık görüntüsü 15.00). **Latte** adet 1 ekleyin (90.00). Çalışan hesap 135.00 TL.
4. *Adisyonu kapat* → hesap 135.00 TL olarak sabitlenir, masa 1 yeniden Boş olur.
5. *Ödeme*: Nakit 40.00 → *Ödemeyi kaydet* (kalan 95.00). Kart 95.00 → tam ödendi, iki ödeme kaydedildi.
6. Raporlar: Q1'de **Çay** en üstte (adet, bugünkü kapalı adisyonları yansıtır); Q2'de **Elif Demir** 1,450.00 TL (en iyi garson); Q7'de Kart ~%74 / Nakit ~%26; Q10'da **Ana Yemekler** 2,130.00 TL; Q11'de 7 günlük çubuk grafik, bugün 4,490.00 TL.
7. Hata durumları veritabanı tetikleyicileri tarafından yakalanır ve kullanıcı dostu bildirimlerle gösterilir: dolu bir masada adisyon açmayı, pasif bir ürün eklemeyi (Mevsim Meyveli Pasta, ID 26), kapalı bir adisyondan satır silmeyi, fazla ödeme yapmayı veya boş bir adisyonu kapatmayı deneyin.

### Depo düzeni (ilgili dosyalar)

```
D:\project\
├─ app/
│  ├─ app.py                 # Flask uygulaması (tüm rotalar, veritabanı erişimi, şablon filtreleri)
│  ├─ templates/
│  │  ├─ base.html           # Yerleşim, üst çubuk, bildirimler, alt bilgi
│  │  ├─ dashboard.html      # Masa durumu, KPI'lar, açık adisyonlar listesi, akış diyagramı, pencere
│  │  ├─ check.html          # Adisyon detayı, sipariş kalemleri, ürün ekleme paneli, ödeme paneli
│  │  ├─ checks.html         # Filtre sekmeli adisyon listesi
│  │  ├─ reports.html        # KPI satırı, Q1/Q2/Q7/Q10/Q11 kartları + grafikler, açık masalar
│  │  └─ error.html          # Veritabanı ipucuyla 404 / 500 sayfaları
│  └─ static/
│     ├─ css/style.css       # Modern renk paleti (lacivert/mavi/amber, yeşil=Boş, kırmızı=Dolu)
│     └─ js/app.js           # Pencere açma/kapama, ürün filtresi, Enter kısayolu, bildirim kapatma
├─ BMU1211_Takim00_Betik.sql # Kaynak T-SQL betiği (UTF-8 BOM, CRLF)
├─ BMU1211_Takim00_Rapor.docx / .pdf
├─ BMU1211_Takim00_Sunum.pptx
├─ requirements.txt          # Flask, pyodbc
├─ .gitignore                # build/, __pycache__/, *.bak, .venv/ vb.
├─ .gitattributes            # text=auto, pdf/docx/pptx için binary, *.sql/*.ps1 için CRLF
└─ docs/screenshots/         # Bu README için uygulama ekran görüntüleri
```

> **Not:** `build/` klasörü teslim dosyalarını üretmek için kullanılan oluşturucu betikleri ve kalite kontrol yardımcılarını içerir. Git tarafından yok sayılır ve web uygulamasını çalıştırmak için gerekli değildir.
