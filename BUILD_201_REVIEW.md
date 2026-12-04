# REVIEW BUILD EA #201 — `mt5/Experts/RayyanM15_entry.mq5`

> **Lingkup dokumen ini SENGAJA KETAT: hanya build #201** (`RayyanM15_entry.mq5` @ commit `9369ed8`).
> Tidak ada data dari file, build, atau sistem lain yang dipakai sebagai bahan review.
>
> **Status: review + SATU perubahan diotorisasi pemilik (dieksekusi, BELUM di-commit/push).**
> Penghapusan trigger 7000 atas perintah eksplisit pemilik 2026-12-04 — rinci di §7.
> Temuan A–K tetap **MENUNGGU PERSETUJUAN PER ITEM**.
>
> **Ketentuan pemilik (berlaku permanen):** setiap ketetapan/prinsip/strategi/management yang
> **dikunci** dilarang ditambah atau diubah diam-diam tanpa perintah dan izin eksplisit.
> Di file ini, blok entry diberi marker resmi:
> `// === BEGIN LOCKED POWERFULL ENTRY RULES: USER AUTHORIZATION REQUIRED FOR ANY CHANGE ===` (baris 3111).
> Semua temuan A–K di bawah berstatus **MENUNGGU PERSETUJUAN PER ITEM** — kecuali satu perintah
> eksplisit pemilik 2026-12-04 (penghapusan trigger 7000) yang sudah dieksekusi; lihat §7.

- Tanggal review: 2026-12-04 (UTC)
- Metode: review statis menyeluruh atas seluruh 4.664 baris file + verifikasi fakta build via GitHub Actions (run #365 saja)

---

## 1. Identitas build #201

| Item | Nilai |
|---|---|
| Nomor build EA | **#201** |
| File source | `mt5/Experts/RayyanM15_entry.mq5` (4.664 baris) |
| Commit | `9369ed8d8e64f1b6550622780b5d0d8b104d6ae5` — "Set EA build number 201", 2026-12-03 16:18 WIB |
| Kesesuaian | headSha run CI = `9369ed8` = HEAD workspace → source di repo **identik** dengan yang dikompilasi |
| Workflow | `Rayyan POWERFULL build`, run **#365** (ID `47065334317`), **SUCCESS** |
| Compile | MetaEditor **0 errors, 0 warnings** (workflow memaksa nol warning) |
| Guard entry rules | Step "Verify isolated M15 entry rules" **LOLOS** — tanpa referensi M5 di dalam fungsi entry; pemicu weakening wajib ada; pemicu usang `buyLayerExtremeNow/sellLayerExtremeNow` dilarang |
| Artifact | `RAYYAN-M15-ENTRY-EA-BUILD-201` — ID `15698712776`, 375.389 byte, 2026-12-03T08:19:30Z, retensi 14 hari (**kedaluwarsa ± 2026-12-17**) |
| Isi artifact | `RayyanM15_entry.ex5`, `RayyanM15_entry.mq5`, compile log, `RAYYAN_REPORT.md` |
| Tautan | https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/47065334317 |
| Mode default | `StandaloneD1Mode=true` — satu simbol, tanpa panggilan Gateway/WebRequest, timer 50 ms |

---

## 2. Area TERKUNCI — diverifikasi utuh di build #201 (TIDAK diubah, TIDAK diusulkan diubah)

Semua verifikasi di bawah berasal dari isi file itu sendiri (kode + komentar + marker).

**Entry — `powerTryD1ExtremeEntry` (baris 3112–3563, di dalam blok BEGIN LOCKED baris 3111)**
- Marker modul `EnablePowerfullExtremeOpenEntry`; OFF hanya mematikan entry baru, posisi eksisting tetap dikelola (3119–3126).
- Blackout **40 detik terakhir M15**: `candleElapsed>=860 && <900` (3128–3134) — aktif benar karena pemanggil mengoper `entryM15BarTime` dari `CopyRates(PERIOD_M15)` (4552–4565); jalur posisi manajemen tetap memakai snapshot M5 sesuai desain di dalam file ("the M5 snapshot above remains dedicated to the unchanged position manager", 4551).
- Guard DemoOnly, geometri point/tick, spread hanya informasi (3136–3152).
- Arah dari **konsensus struktur confirmed-swing H4 + H1** (`powerCachedConsensusStructure`; H4 primer, H1 konfirmasi — komentar 3154–3155); struktur campuran/neutral = tunggu (3160–3168).
- SL wajib valid: `PowerfullStopLossPips>0` dan `StandalonePipSize>0`, selain itu `BLOCKED_SL_PIPS` (3170–3176) — fail-closed.
- Wajib akun **hedging** bila layer>1 (3178–3184); hitung posisi side per simbol (3186–3197); cap layer `MathMax(1,MathMin(5,...))` (3203–3209); larangan basket dua arah `D1_MIXED_SIDE_GUARD` (3210–3214).
- **Kualifikasi ekstrem 1.000 broker points** Open→extreme (`PowerfullMinExtremeDistancePoints`, input baris 19; pakai 3241–3247).
- Trail per-kandidat ekstrem: ekstrem baru yang lebih jauh mengganti kandidat dan mengulang jejak pelemahan; reset per candle M15 (3229–3260).
- **Kontinuation layer 2+**: butuh harga side sama lebih baik ≥0,5 tick dari fill terakhir (`buyLayerPriceImproved/sellLayerPriceImproved` 3199–3201) + gate arah/warna candle (3249–3253).
- **Adaptive weakening**: `PowerfullWeakeningRangePercent` (0,25) dari range M15 live, clamp min 1 / maks 4 tick (input 20–21; kalkulasi 3277–3282).
- **Relief Tick Volume**: hanya memperpendek trail maks 2 tick, tidak pernah memblokir (3284–3325).
- **Duplicate-price guard** `D1_LAYER_PRICE_DUPLICATE` ±0,5 tick terhadap semua layer side sama (3382–3410).
- SL PIP: `powerBuildPipStopLoss` (3080–3110) — align tick size, toleransi 0,01 tick, cek `SYMBOL_TRADE_STOPS_LEVEL`, gagal = entry diblokir tanpa melebarkan SL.
- Pre-check margin penuh via `OrderCheck` (3424–3462); pengiriman market `powerTrade.Buy/Sell` dengan magic `POWERFULL_MAGIC=4104451` (3464–3478).
- **Verifikasi SL pasca-fill** + koreksi `PositionModify` bila SL broker meleset >0,5 tick (3480–3509) — *lihat temuan B untuk celah tiebreak-nya*.
- Ekstrem dikonsumsi (trail di-rescan) **hanya setelah fill terkonfirmasi** `TRADE_RETCODE_DONE/PLACED/DONE_PARTIAL`; gagal = boleh coba lagi (3511–3527).

**Manajemen posisi — `powerManagePositions` (4133), `powerManageLossRescue` (3725), `powerManageDynamicTP` (4047)**
- HARD LOSS GUARD dipertahankan sebelum TP virtual mana pun (4163–4174): distance adverse ≥ hard limit → close.
- ~~Trigger darurat M15: jarak ekstrem live M15 ≥ `POWERFULL_M15_RESCUE_EXTREME_POINTS` (7000) + melawan arah → close hanya bila projected net positif.~~ **SUDAH DIHAPUS sampai akar atas perintah eksplisit pemilik 2026-12-04 — lihat §7. Arming LOSS_RESCUE utama (baris 4168: semua posisi non-TP di-set LOSS_RESCUE tiap tick) TIDAK tersentuh, sehingga pipeline rescue→TP utuh.**
- LOSS_RESCUE **eksklusif per layer** sampai aktivasi: net ≥ +$3 (`powerPriceForNetTarget` via `OrderCalcProfit`) DAN peak-net ≥ 3 DAN harga aktivasi tercapai DAN struktur M15+H1+H4 searah (3802–3830) → mode TREND_HOLD + TP1/TP2 aktif.
- Fase rescue dua rebound per ticket (phase 0–3, ambang ±2 tick / 1 tick) dengan keluar awal hanya pada konfirmasi kegagalan struktural M5+M15 saat net positif (3834–3915); SL broker + hard guard = proteksi kerugian terakhir.
- TP1 = **retracement 35%** dari peak (`tp1Price = entry ± favourableMove×0.65`, 4069–4070; label "TP1 35% RETRACEMENT" 4315; log 4126–4134) — **factors 0,65 dan teks "retracement 35%" KONSISTEN**: TP1 tersentuh bila harga tertarik 35% dari peak (100%−65%=35%); bukan bug, sudah saya verifikasi silang. TP2 = jarak harga tetap **$1.50** (`POWERFULL_TP2_TRAIL_PRICE_DISTANCE`, baris 70), trail mengikuti harga eksekutabel, **freeze** + close request bila momentum M15 melemah DAN struktur H4/H1/M15 atau S/R dinamis gagal (4088–4124).
- `powerProjectedNet` **fail-closed**: net = 0 sebelum history deal + commission/fee posisi terbaca (3602–3650) — mencegah "profit fiktif" memicu close/aktivasi.
- Weekend close: Jumat ≥ `PowerfullFridayCloseHour:Minute` (default 21:30) waktu server broker → tutup semua posisi POWERFULL + hapus pending (3691–3701, 4479–4484).

**Keamanan operasional & hygiene yang sudah benar di file ini**
- Default `PowerfullStopLossPips=0.0` → `STANDALONE_CONFIG_INVALID`, entry mati sampai dikonfigurasi (1529–1541).
- Mode standalone: nol panggilan jaringan (OnInit 1518–1553; `powerPublishState` standalone hanya Print, 4371–4379).
- Gate `QUOTE_STALE` memakai domain clock broker yang benar: `TimeCurrent()*1000 - tick.time_msc`, window −3/+5 dtk (4489–4494).
- Tick tidak berubah (±0,1 tick) → manajemen dilewati; hindari kerja berulang (4497–4503).
- Countdown chart mengikuti **M15** (1942–1948); warna chart bull/bear disamakan dengan APK (1567–1573).
- Logging sesi: folder `SESSION_<stamp>_<seq>` dengan loop anti-tabrakan sequence (312–357); deal ditandai `PW_DEAL_*` supaya tidak dobel; penulisan CSV memverifikasi ukuran baris setelah tulis (485–500); semua `FileOpen` punya jalur `INVALID_HANDLE` + `FileClose`.
- Cleanup **32 key GV per-ticket** saat posisi tertutup penuh (sempurna 33 sebelum penghapusan §7; partial close sengaja mempertahankan state).
- `OnTradeTransaction` (993–1024): murni diagnostik/pencatatan; redraw dashboard ditunda ke timer, tidak menunda order.
- Objek guide TP live dibersihkan rutin oleh `powerUpdateTrailingTPChart` via daftar `keepNames` (4355–4367) — *saat EA aktif*; saat EA **dilepas** lihat temuan A.

---

## 3. TEMUAN — seluruhnya di dalam `RayyanM15_entry.mq5`, semuanya MENUNGGU PERSETUJUAN

> Catatan penomoran: huruf **A–F** tetap sama dengan draf pertama (supaya rujukan Anda tidak bergeser).
> Huruf **G** draf pertama (item Ledger `RAYYAN_NOTE.md`) **dihapus** — di luar lingkup build #201.
> Temuan baru dari pembacaan mendalam kedua masuk sebagai **H–K**.

Klasifikasi risiko:
- **NON-STRATEGI** = tidak menyentuh aturan entry/SL/LOSS_RESCUE/TREND_HOLD/TP/jam kerja; perilaku trading tidak berubah.
- **PERLU KEPUTUSAN ANDA** = bersinggungan dengan timing/perilaku manajemen atau area terkunci.

### A. Objek chart tertinggal saat EA dilepas/reinit — NON-STRATEGI
- **Lokasi:** `OnDeinit` 1584–1605; `powerDashboardDelete()` 1224–1226 (dideklarasikan 209, **tidak pernah dipanggil**); objek dashboard `RAYYAN_DASH_*` (1028, 1310+); guide TP `RAYYAN_DYNAMIC_TP*` (4216); kotak `RAYYAN_CLOSE_BOX_*/RAYYAN_CLOSE_TXT_*` (953–954).
- **Masalah:** `OnDeinit` hanya menghapus `RAYYAN_MT5_BAR_TIMER`, prefix `RAYYAN_TREND_TP25_*`, `RAYYAN_RIGHT_PRICE_*`, tiga objek dash lama (`M5RING/M5CLOCK/REFRESH`), `RAYYAN8_SR_*`, dan `RAYYAN_DYNAMIC_SR_*`. Yang **tidak** terhapus: seluruh panel dashboard `RAYYAN_DASH_*` (BG, TITLE, QUOTE, kartu candle M15/H1/H4, statistik sesi, OPEN rows…), guide TP1/TP2 per layer `RAYYAN_DYNAMIC_TP*`, dan label/box `RAYYAN_CLOSE_*`. `ObjectsDeleteAll(0,RAYYAN_DASH_PREFIX)` sudah ada di `powerDashboardDelete()` tetapi fungsi itu dead code.
- **Dampak:** chart MT5 penuh objek yatim setelah EA dicabut/ganti simbol-TF; verifikasi visual dan screenshot laporan terganggu.
- **Usulan:** panggil `powerDashboardDelete()` di `OnDeinit` + hapus prefix `RAYYAN_DYNAMIC_TP` (pola loop yang sama dengan `RAYYAN_DYNAMIC_SR_`). Putuskan terpisah apakah `RAYYAN_CLOSE_*` sengaja dipertahankan sebagai anotasi riwayat (bila ya, biarkan). Nol dampak trading.

### B. Tiebreak verifikasi SL pasca-fill bisa menarget ticket salah — **DI DALAM BLOK LOCKED (3111–3563)** → wajib izin eksplisit Anda
- **Lokasi:** 3480–3509; kunci: `if(openedMs>=newestPositionMs)` baris 3492.
- **Masalah:** "posisi terbaru" dipilih dari `POSITION_TIME_MSC` dengan `>=`. Jika dua posisi side sama punya milidetik pembukaan **sama** (fill beruntun), posisi terakhir yang di-iterasi yang menang — belum tentu yang baru terisi. `PositionModify(verifiedTicket, sl, 0.0)` lalu dapat **menimpa SL layer lama**.
- **Dampak:** SL layer lama tidak sesuai rencana risiko. Tidak mengubah kapan order dikirim/ditutup.
- **Usulan:** identifikasi deal hasil fill secara deterministik — `ulong posId=(ulong)powerTrade.ResultOrder();` cocokkan `POSITION_IDENTIFIER==posId`; fallback "terbaru" hanya bila tidak ditemukan. Karena berada di dalam blok ber-marker LOCKED, item ini **tidak dikerjakan tanpa perintah eksplisit Anda**, meski isinya bukan aturan entry.

### C. Dead code besar + parameter mati — NON-STRATEGI
- **Lokasi:**
  - `if(true){ ... return; }` baris **4595–4604** → ± 60 baris setelahnya (4606–4662) unreachable di semua mode: planner legacy (`powerCancelDisabledPending`, `powerBuildModel`, `powerProjectBounds`, seed `powerPlacePendingSide`).
  - Fungsi yang hanya terpanggil dari blok mati: `powerBuildModel` (± 2716), `powerPlacePendingSide` (± 3001; expiry-nya `barTime+PeriodSeconds(PERIOD_M5)` baris 3046), `powerCancelDisabledPending`, `powerProjectBounds`.
  - Parameter `askHigh`/`askLow` pada `powerTryD1ExtremeEntry` (signature 3112–3115) **tidak pernah dibaca** di badan fungsi; pemanggil mengoper `tick.ask, tick.ask` (4560–4561).
- **Dampak:** tidak mengubah perilaku; risiko = pemelihara "memperbaiki"/mengaktifkan kode yang seharusnya mati; file 4.664 baris sulit diaudit.
- **Usulan:** hapus blok `if(true)` + kode unreachable + fungsi yang hanya dipanggil darinya. Parameter `askHigh/askLow`: hapus (non-strategi) ATAU isi dengan tracking ask-extreme candles (perubahan perilaku — **bukan** usulan, butuh perintah terpisah). Guard CI hanya memindai badan `powerTryD1ExtremeEntry` s/d `powerClosedDealStats`, jadi penghapusan blok mati tidak melanggar guard.

### D. Clock mixing di jalur gateway legacy (latent di build #201) — NON-STRATEGI
- **Lokasi:** baris **1743** `long localNowMs=(long)TimeLocal()*1000;` di `processTradeQueue` — hanya jalan saat `StandaloneD1Mode=false` (mode default #201 tidak pernah sampai sini). Jalur gateway legacy lain yang juga latent (tidak berdefek, hanya untuk kelengkapan audit): `powerRefreshConfig` HTTP 2591, `powerPublishState` HTTP 4394+ — keduanya ter-rate-limit benar dan mati di mode standalone #201.
- **Masalah:** umur quote order MARKET = `TimeLocal()` (jam PC) − `refTickMs` (waktu tick broker), window −5/+15 dtk. Selisih zona waktu jam PC vs server broker (berjam-jam) membuat semua order MARKET `QUOTE_EXPIRED` — atau lolos pada kondisi jam yang tidak dimaksudkan.
- **Usulan:** samakan domain clock (broker vs broker) bila mode gateway akan dipakai lagi. Untuk build #201 yang standalone, item ini opsional.

### E. Beban komputasi per-tick di jalur manajemen — **PERLU KEPUTUSAN ANDA** (timing manajemen)
- **Lokasi & biaya per tick per simbol** (semua dalam file ini):
  - `powerManagePositions` (4133): 3× `powerConfirmedSwingStructure` tanpa cache (4140–4142; masing-masing `CopyRates` 180 bar + scan pivot, 3937–3967) + `CopyRates` M15 (4144).
  - `powerManageLossRescue` (3725) **per posisi**: 6× swing scan (M5×2, M15×2, H1, H4 — 3730, 3768–3771, 3792–3793) + 2× `powerA6StructureBreak` (`CopyRates`, 3767–3769) + 2–3× `powerProjectedNet` (`HistorySelectByPosition` + loop deal, 3602).
  - `powerManageDynamicTP` (4047) **per posisi**: 3× `powerLatestSwingLevels` (`CopyRates` 100 bar, 4092–4103) + `powerLiveCandleDirection` + `powerProjectedNet`.
  - Dengan 5 layer LOSS_RESCUE: ± 30–40 scan 100–180 bar **per tick** — jalur terberat di EA ini; di bawah Winlator dapat menunda evaluasi tick.
- **Catatan penting:** file ini **sudah punya** pola cache per-candle untuk dashboard (`powerDashboardCachedSwingStructure`, 1296–1308) — nilai struktur hanya berubah saat candle baru closed, sehingga cache per-candle **semantis sama** dengan scan berulang untuk pembacaan struktur.
- **Usulan minimum-invasif (bila Anda izinkan):** (1) reuse pola cache per-candle untuk swing-structure di jalur manajemen; (2) throttle `powerProjectedNet` per ticket (mis. ≥250 ms) — ambang/aturan TIDAK diubah, hanya sampling waktu dibaca. Wajib demo-test: bandingkan keputusan LOSS_RESCUE/TP terhadap baseline #201 di data yang sama.

### F. Komentar yang bertentangan dengan kode (risiko "perbaikan" yang salah) — NON-STRATEGI (teks saja)
- Baris **3156**: "Live M15 candle color is informational only; it is not an entry requirement." dan baris **3337**: "M15 candle color is NOT an entry filter." — bertentangan dengan `buyReady` (3346) / `sellReady` (3351) yang **mewajibkan** `entryM15Direction<0` (BUY) / `>0` (SELL). Kode konsisten dengan blok LOCKED; komentarnya yang salah.
- Baris **4601**: status `"D1 Human Price Extreme active"` — penyebutan era M5 di EA M15 (jalur status saja).
- Baris ± **4607** (dalam blok mati C): komentar "A new M5 candle…" mengacu ke engine yang tidak pernah jalan.
- Baris **19**: komentar input `PowerfullMinExtremeDistancePoints` masih menulis "M5 Open-to-extreme" padahal EA ini M15 (komentar warisan fork dari baseline M5 #190; nilai 1000 sendiri benar dan permanen sepanjang riwayat).
- **Dampak:** orang bisa "mengoreksi kode mengikuti komentar" (membuang gate warna M15) = pelanggaran aturan terkunci. Usulan: koreksi komentar saja, nol perubahan logika.

### H. Marker blok LOCKED tidak ditutup — NON-STRATEGI (teks saja), bersebelahan dengan area terkunci
- **Lokasi:** `// === BEGIN LOCKED POWERFULL ENTRY RULES ... ===` baris **3111**; **tidak ada** `END LOCKED` di seluruh file (diverifikasi grep).
- **Dampak:** batas area terkunci tidak eksplisit; alat/pemelihara manusia sulit menentukan di mana blok berakhir (secara de facto berakhir setelah `powerTryD1ExtremeEntry`, ± 3563).
- **Usulan:** tambah satu baris komentar `// === END LOCKED POWERFULL ENTRY RULES ===` tepat setelah penutup fungsi entry. Komentar murni; karena menyentuh area ber-marker, tetap menunggu izin Anda.

### I. "Recovery gate" hanya dihitung, tidak pernah dipakai + flag GV tulis-saja — **WILAYAH STRATEGI TERKUNCI → laporan saja, keputusan Anda**
- **Lokasi:** `powerManageLossRescue` baris **3781–3796**.
- **Fakta kode:** komentar 3781–3783 mendeskripsikan gerbang: "Recovery gate: price must be outside the peak-to-entry/open zone, projected net must be positive, and both closed M5 and M15 structures must confirm the original position direction." Kode kemudian menghitung `recoveryLossZone` (3787–3789) dan `outsideRecoveryLossZone` (3790) — **keduanya tidak pernah dibaca di mana pun** (grep: hanya 3787/3790). `PW_LR_WAS_NEG_` di-set (3794–3796) tapi **tidak pernah dibaca** (hanya muncul di daftar cleanup 3673/3819). `peakPrice` (3783–3784) hanya mengalir ke kode mati tersebut.
- **Dua kemungkinan, tidak bisa disimpulkan dari file ini:**
  1. Gerbang memang **sengaja dilepas** di suatu revisi → yang tersisa komentar + kode mati (harusnya: bersihkan komentar/kode, perilaku tetap).
  2. Gerbang **hilang tanpa sengaja** → ada regresi perilaku terhadap niat yang terdokumentasi di komentar (harusnya: pasangkan kembali — itu perubahan perilaku).
- **Tindakan saya: NOL.** Ini wilayah LOSS_RESCUE yang Anda kunci. Mohon putuskan: (1) bersihkan jejaknya saja, (2) pulihkan gerbangnya, atau (3) biarkan apa adanya dan catat.

### J. Akumulasi GlobalVariable tanpa batas antar-sesi — NON-STRATEGI (hygiene)
- **Lokasi:** `powerSessionMarkDealSeen` set `PW_DEAL_<deal>` per deal (262–267) — tidak pernah dihapus; `PW_SID_<positionId>` + `PW_SID_SEQ_<positionId>` di-set saat sesi mulai/entry (330–357, 449–451) — tidak pernah dihapus; `PW_TCTX_*` per positionId (754–897) — tidak pernah dihapus.
- **Dampak:** storage terminal tumbuh terus (satu GV per deal/posisi/sesi selamanya); tidak merusak keputusan trading, tapi memperlambat pemeliharaan terminal dan menyulitkan audit. Cleanup per-ticket yang ada (3673) hanya mencakup key per-**ticket**, bukan per-**position/deal**.
- **Usulan:** hapus `PW_SID_*`/`PW_SID_SEQ_*`/`PW_TCTX_*` posisi tsb. saat cleanup posisi tertutup penuh; tambahkan sweep `PW_DEAL_*` yang lebih tua dari N hari di awal sesi baru. (Perubahan pada logging/hygiene, bukan aturan.)

### K. Retry close TP1/TP2 tanpa throttle — **PERLU KEPUTUSAN ANDA** (berdampak ke perilaku retry eksekusi)
- **Lokasi:** `powerManageDynamicTP` 4110–4134; pola sama di jalur LOSS_RESCUE 3751, 3864, 3906.
- **Masalah:** bila `powerClosePosition` gagal (requote/retcode broker), request close + `Print("... CLOSE REQUEST ...")` diulang **setiap tick** sampai berhasil — spam log dan rentetan request broker tanpa jeda. (Jalur rescue punya throttle log 1 dtk untuk logging struktur, tapi tidak untuk request close.)
- **Usulan:** jeda retry singkat per ticket setelah close gagal (mis. 500 ms–1 dtk) — kapan boleh close TIDAK diubah, hanya frekuensi percobaan ulang saat gagal. Menyinggung timing eksekusi → menunggu izin Anda.

---

## 4. Observasi internal file (bukan usulan perubahan — wilayah strategi)

1. `POWERFULL_M15_RESCUE_EXTREME_POINTS = 7000.0` (baris 69, `#define` compile-time) adalah **point absolut** yang sama untuk semua simbol; jarak ekonominya berbeda antar simbol dengan digit/point berbeda (gold 2 digit: $70; gold 3 digit: $7). Tidak diubah — wilayah LOSS_RESCUE.
   **Resolusi asal-usul angka (ditelusuri 2026-12-04 atas pertanyaan pemilik; pemilik mengoreksi angka ingatannya: mula-mula "4000", lalu "1000"):** (a) Build #200 dan #201 **identik byte-per-byte** — blob SHA file sama (`019ed4ac…`); commit "Set EA build number 201" (`9369ed8`) HANYA mengubah label nomor build di workflow (3 titik '200'→'201'), nol perubahan source. (b) **7000.0 ada di SELURUH 31 versi riwayat file** di GitHub — dari commit pembuatan `0acbcb92` (fork dari baseline "verified EA #190", 2026-12-02) sampai `b06d6bf5` (#200) — tidak pernah berubah, dan **angka 4000 tidak pernah ada** di riwayat mana pun. (c) Angka **1000 memang ada dan permanen** di #201 — tetapi itu konstanta aturan yang **BERBEDA**: `input int PowerfullMinExtremeDistancePoints=1000` (baris 19; dipakai 3225–3226) = jarak minimum Open→ekstrem M15 untuk kualifikasi kandidat ekstrem **entry**; nilainya juga **identik di seluruh 31 versi riwayat**. Satu-satunya nilai lain dari konstanta rescue yang pernah ada: **3000.0** pada lineage backup lama `RayyanD1Standalone_127_BACKUP_ENTRYFIX/FIB_STRUCTURE.mq5` (di luar lingkup #201; dicatat hanya sebagai konteks, bukan bahan ubah). (d) Kesimpulan: **7000 (trigger darurat LOSS_RESCUE) tidak bertentangan dengan 1000 (kualifikasi ekstrem entry)** — dua aturan terkunci berbeda dengan objek ukur berbeda; 1000 tidak pernah menjadi ambang rescue, dan 7000 tidak pernah menjadi syarat entry. Sesuai perintah bersyarat pemilik ("jika #200 tidak punya 7000, hapus"): karena #200 PUNYA 7000, syarat TIDAK terpenuhi → tidak ada yang dihapus pada tahap itu. **PERINTAH BERIKUTNYA (2026-12-04, tanpa syarat):** "hapus sampai akar RESCUE_EXTREME_POINTS 7000.0 di semua build yang memakai 7000" → **DIEKSEKUSI** pada 2 file; lengkap di §7.
2. `latestBuyLayerEntry/latestSellLayerEntry` (3186–3197) memakai tiebreak `>=` serupa dengan B; dampaknya konservatif (uji better-price ≥0,5 tick tetap berlaku). Dicatat untuk kelengkapan.
3. Artifact build #201 kedaluwarsa ± **2026-12-17** — unduh dari run #365 bila perlu disimpan.
4. Dua idiom seleksi posisi dipakai bergantian di file ini dan **dua-duanya valid di MQL5**: `PositionGetTicket(i)` (auto-select) dipakai di `powerApplyWeekendClose` 3704–3707, sementara loop lain memanggil `PositionSelectByTicket(ticket)` eksplisit (mis. 4264, 3736-an). Tidak ada bug; dicatat agar tidak disalahartikan sebagai ketidakkonsistenan berbahaya.
5. `powerPublishState` 4371–4380 di mode standalone hanya `Print` ter-throttle (interval `POWERFULL_STATUS_INTERVAL_MS`) — sesuai desain "no network in OnTick"; tidak ada tindakan yang diusulkan.

---

## 5. Rencana verifikasi BILA revisi disetujui (belum dijalankan)

1. Kerjakan **hanya item yang Anda setujui**, satu commit per item, hanya pada `mt5/Experts/RayyanM15_entry.mq5`.
2. Build baru via `Rayyan POWERFULL build` (`workflow_dispatch`, `ea_build_number` = nomor baru menurut Anda, mis. 202) — wajib lolos: step guard "Verify isolated M15 entry rules" + MetaEditor **0 errors 0 warnings**.
3. Demo-test per item sebelum dianggap final:
   - **A**: cabut EA → semua `RAYYAN_DASH_*`/`RAYYAN_DYNAMIC_TP*` hilang dari chart.
   - **B**: dua layer side sama beruntun → log "D1 SL VERIFY" men-ticket yang benar (butuh izin Anda — blok LOCKED).
   - **C/F/H**: tidak ada perilaku yang diuji; verifikasi visual diff source.
   - **E/K (bila disetujui)**: jalankan demo dengan data yang sama terhadap baseline #201; bandingkan setiap keputusan LOSS_RESCUE/TP1/TP2.
   - **J**: buka-tutup beberapa sesi → hitung GV `PW_*` sebelum/sesudah.
4. Compile sukses ≠ bukti runtime; forward test demo tetap wajib sesuai budaya build notes Anda.

---

## 6. Pernyataan kepatuhan

- Dokumen ini menambah file `BUILD_201_REVIEW.md`. Source yang diubah **hanya** sesuai perintah eksplisit pemilik 2026-12-04: penghapusan trigger 7000 pada `RayyanM15_entry.mq5` + `RayyanD1Standalone_127_BACKUP.mq5` (§7). Tidak ada file lain yang disentuh. Tidak ada commit, push, atau PR.
- Tidak ada data selain build #201 yang dipakai sebagai bahan review (fakta run/artifact #365 dari GitHub diambil khusus untuk mengidentifikasi build #201 itu sendiri).
- Area terkunci (entry, SL, LOSS_RESCUE, TREND_HOLD, TP1/TP2, manajemen posisi, weekend close, logging sesi) **tidak diusulkan perubahan apa pun** dari sisi review — kecuali item yang secara eksplisit menunggu keputusan Anda (B, E, I, K). Satu-satunya perubahan yang **benar-benar dieksekusi** adalah perintah eksplisit pemilik 2026-12-04 (hapus trigger 7000), bukan temuan review — rinci di §7.

---

## 7. LOG PERUBAHAN — DIOTORITASKAN PEMILIK (2026-12-04)

**Perintah (verbatim):** *"hapus sampai akar **RESCUE_EXTREME_POINTS 7000.0 di semua build yang memakai 7000.**"* — didahului pernyataan *"berarti kita lanjut build #201 dan seterusnya."*

**Penentuan scope:** file yang memakai 7000 = `mt5/Experts/RayyanM15_entry.mq5` (source build #200 & #201 — identik byte) dan `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`. Backup `…_BACKUP_ENTRYFIX.mq5` & `…_BACKUP_FIB_STRUCTURE.mq5` memakai **3000** (bukan 7000) → **TIDAK disentuh**.

**Dihapus dari `RayyanM15_entry.mq5` (4664 → 4624 baris, bersih −40):**
1. `#define POWERFULL_M15_RESCUE_EXTREME_POINTS 7000.0` (bekas baris 69).
2. Entri `"PW_LR_M15_EXTREME_CLOSE_"` dari array cleanup GV per-ticket (`keys[33]` → `keys[32]`).
3. Blok close darurat M15-extreme di `powerManageLossRescue` (bekas 3742–3760): jalur "close hanya bila net positif" + "wait positive" + `Print`-nya.
4. Deklarasi `liveM15`/`haveM15` di `powerManagePositions` (bekas 4142–4143) — wajib ikut, mencegah warning unused-variable di CI.
5. Blok trigger "M15 live extreme ≥ 7000 point melawan arah" di `powerManagePositions` (bekas 4176–4192) beserta string alasan close `LOSS_RESCUE_M15_LIVE_EXTREME_7000_POINTS`.

**Dihapus dari `RayyanD1Standalone_127_BACKUP.mq5` (4768 → 4715 baris, bersih −53):** lima akar yang sama pada struktur generasi lama — define; array `keys[26]`→`keys[25]`; blok rescue 3854–3871; deklarasi (baris `MqlRates liveM5[],liveM15[]` dipecah → `liveM5` DIPERTAHANKAN, masih dipakai `m5LiveAgainst` di 4197); blok trigger 4191–4222 (termasuk lokal `m15ExtremeDistancePoints`/`m15LiveExtremeAgainst` dan komentar 4 barisnya).

**Yang SENGAJA TIDAK dihapus (verifikasi pasca-edit):**
- **Jalur arming utama LOSS_RESCUE utuh** — di file M15: semua posisi non-TP di-set mode LOSS_RESCUE tanpa syarat tiap tick (kini baris 4168, komentar *"LOSS_RESCUE retains exclusive management ownership"*); di backup: dua jalur (`peakNet<=2.0` kini 4172 + `rescueRequired`). ⇒ **Pipeline LOSS_RESCUE → aktivasi +$3 → TREND_HOLD → TP1/TP2 tidak terpengaruh sama sekali.**
- HARD LOSS GUARD, broker SL, weekend close, TP1 retracement 35%, TP2 trail $1.50, aturan entry 1000-point (`PowerfullMinExtremeDistancePoints` — angka yang Anda koreksi tadi, tidak disentuh), semua aturan terkunci lain.
- **Slice guard CI tidak tersentuh**: semua edit berada DI LUAR rentang teks `powerTryD1ExtremeEntry`→`powerClosedDealStats`; token wajib/terlarang guard tidak berubah.

**Perubahan perilaku (sesuai perintah):** mekanisme *"candle M15 live bergerak ≥ 7000 point melawan posisi → coba close segera HANYA bila projected net positif"* hilang. Proteksi posisi kini: HARD LOSS GUARD + broker SL + mesin rescue normal (fase dua rebound / peakNet≤$2). Take-profit tidak terpengaruh.

**Verifikasi teknis (tanpa compiler MQL5 lokal — bukti akhir kompilasi = CI Anda):**
- Grep presisi `RESCUE_EXTREME|PW_LR_M15_EXTREME_CLOSE_|m15Emergency|m15Extreme|7000` → **0** di kedua file (sisa grep lebar hanya substring tak terkait: `liveM15Range`, `liveM15Direction`, `liveM15VolumeRates`, teks dashboard entry).
- Brace seimbang: M15 `540/540` (sebelum 546/546), backup `539/539` (sebelum 548/548) — pasangan terhapus genap.
- Review diff penuh: M15 = 5 hunk, backup = 5 hunk; **murni hapus** (+6 baris tulis-ulang deklarasi/array), nol perubahan logika lain. `git diff --stat`: 2 files, 6 insertions(+), 99 deletions(−).
- `liveM5`/`haveM5` backup masih terpakai (4197) → tidak ada variabel yatim baru.

**Catatan:**
- GV legacy `PW_LR_M15_EXTREME_CLOSE_<ticket>` dari build lama (#≤201) tidak lagi ikut terhapus saat posisi penuh tertutup (entri array ikut dihapus demi "sampai akar"). **Tidak berbahaya** — tidak ada kode yang membacanya; bisa dipurge manual dari terminal bila diinginkan.
- Nomor baris pada §2–§4 yang semula > ~3670 bergeser (−1 s.d. −40 di file M15) pasca-penghapusan; referensi teks/tanda kutip tetap valid.
- **Belum ada commit/push.** Keputusan build menunggu perintah Anda: (1) nomor build berikutnya (mis. 202 — perlu commit bump default workflow `'201'→'202'` sesuai konvensi repo, atau dispatch dengan input), (2) strategi branch — saya hanya boleh push ke branch kerja `arena/a9bc254c-xauusd-scalping-v4`; CI `push:` hanya trigger di `RAYYAN`, jadi build dari branch ini harus lewat `workflow_dispatch --ref`, dan masuknya perubahan ke `RAYYAN` butuh merge/PR menurut Anda.
