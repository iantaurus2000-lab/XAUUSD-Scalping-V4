# BUILD #183 — CUSTOM FIBONACCI + M15 MARKET STRUCTURE/BOS (EA COMPILE VERIFIED)
- Branch: `RAYYAN` only.
- EA source commit: `460a3b72a9db34a583fb7165343139e321694d0f`.
- EA source blob SHA: `8b1691ce089341cfba5eb91eda9e1f2a9e0ebb1e`.
- EA-only workflow run: `46605975282` (workflow run #300).
- Workflow commit (APK job temporarily disabled): `94d3dc863761ae2171674c86dc51d8b8ca423666`.
- MetaEditor result: Standalone BACKUP EA **0 errors, 0 warnings**; Gateway EA **0 errors, 0 warnings**.
- APK job: **SKIPPED** per user instruction; APK work is deferred to the next conversation.
- Artifact: `RAYYAN-127-BACKUP-EA`; artifact ID `15465403907`; SHA256 `05cfc5828152ac73396e291b5c366ee1ed4cedfb66c38af9614b3c95c25ad853`.
- Protected original blob SHA verified unchanged: `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Protected backup #182 blob SHA verified unchanged: `5feda7b5de3d3b78560d490b1f4cd659a1bd0c9c`.
- Scope: only compile-blocking indicator-state declarations and ACK log syntax were repaired in the isolated Build #183 development copy. Custom F1-F8 and 10% tolerance retained; legacy Harmonic and standard Fibonacci modules remain removed.
- Runtime/forward test is not implied by compile success; verify behavior on MT5 demo before live use.

---

# BUILD #183 — CUSTOM FIBONACCI + M15 MARKET STRUCTURE/BOS (SOURCE REVISION)
- Branch: `RAYYAN` only.
- Development file: `mt5/Experts/RayyanD1Standalone_127_BACKUP_FIB_STRUCTURE.mq5`.
- Development source commit: `1d04b81b440ae05935594e1d30a11e0b159c8b82`.
- Development source blob SHA: `38ca2c62c11bcb9c34dde428279c421a2546428e`.
- Workflow pipeline commit: `b56f892f69860bf64e749f01e27a810226b0411c`.
- Trigger: M5 actual live candle remains the entry trigger; M15 is the primary Market Structure/BOS timeframe; H1 live candle direction remains the existing direction filter; H4 remains context.
- Custom Fibonacci: eight user-provided pattern coordinates are dynamically mapped to the latest confirmed M15 swing low/high. They are custom pattern coordinates, not standard Fibonacci ratios.
- Tolerance: 10% of the nearest custom level's adjacent-level spacing.
- New entry eligibility: confirmed M15 BOS, M15 swing structure aligned with the side, and M5 extreme within the custom Fibonacci tolerance zone. Existing M5 extreme weakening, 1,000-point threshold, M5/H1 candle-color rules, layer cap, market-order execution and existing position management are intended to remain intact.
- Dashboard: adds nearest custom F-level/price/distance/zone, M15 BOS/structure, M5 trigger + M15 structure + 10% tolerance status.
- Protection: EA #127 ORIGINAL remains untouched (required blob SHA `eeb24edef340ba11563f5e429be1b348c5df51d0`). Backup #182 remains untouched (required blob SHA `5feda7b5de3d3b78560d490b1f4cd659a1bd0c9c`). Only the isolated development copy is modified.
- Status: source and pipeline updated; compile/artifact/forward-test result pending. Do not treat this note as proof of successful compilation.
- Build #182 baseline source commit: `0c019b57b951d66453e0aa1a978b7e0adce7cd0e`.

---

# RAYYAN EA — BUILD NOTE

Dokumen ini menjadi catatan tetap untuk setiap hasil build EA. Nomor build EA (#188, #189, dan seterusnya) terpisah dari nomor eksekusi GitHub Actions (#312, #313, dan seterusnya). Nomor EA hanya naik satu untuk setiap hasil build EA yang ditetapkan.

## Kunci logika entry POWERFULL — #162

**Status: DIKUNCI. Tidak boleh diubah tanpa izin eksplisit pemilik.**

- Sumber editable: `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`. EA original `RayyanD1Standalone.mq5` tetap dilindungi dan tidak diubah.
- Aktivasi ekstrem: jarak ekstrem live M5 dari Open minimal 1.000 broker points. BUY memakai Low di bawah Open; SELL memakai High di atas Open.
- Setiap layer, termasuk layer 2–5, harus menunggu ekstrem baru yang lebih jauh daripada ekstrem layer terakhir yang berhasil terisi.
- Setiap kandidat ekstrem memiliki trailing pelemahan sendiri. BUY mengikuti kandidat Low terbaru; SELL mengikuti kandidat High terbaru.
- Jika ekstrem baru terbentuk sebelum pelemahan terkonfirmasi, kandidat trail diperbarui ke ekstrem baru dan konfirmasi pelemahan dihitung ulang dari sana.
- Entry hanya setelah trailing pelemahan terkonfirmasi: adaptif 1% dari rentang live M5, dibatasi minimum 2 tick dan maksimum 8 tick (mengikuti parameter).
- Tepat sebelum market order, harga eksekusi harus tetap berjarak minimal 1.000 broker points dari Open M5: BUY menggunakan Ask dan SELL menggunakan Bid. Jika tidak terpenuhi, order tidak dikirim.
- Kandidat ekstrem hanya dikonsumsi setelah broker mengonfirmasi order berhasil. Jika gagal, kandidat boleh mencoba lagi selama seluruh syarat masih terpenuhi.
- Beberapa layer dalam candle M5 yang sama tetap diperbolehkan untuk ekstrem berbeda yang memenuhi seluruh syarat. Tidak ada batas satu entry per candle.
- Maksimal lima layer; satu arah basket; market order saja; spread hanya informasi dan bukan pemblokir.
- Filter warna tetap: BUY = M5 merah + H1 hijau; SELL = M5 hijau + H1 merah; doji memblokir.
- Blackout 40 detik terakhir candle M5 tetap berlaku.
- Tidak menggunakan ATR, warm-up, cooldown, atau candle historis untuk entry.
- Seluruh aturan SL, Profit Lock, LOSS_RESCUE, hard-loss guard, dan manajemen posisi dipertahankan tanpa perubahan pada revisi ini.

### Larangan perubahan
Entry POWERFULL di atas dikunci. Tidak boleh menambah, menghapus, mengubah, atau menafsirkan ulang kondisi entry tanpa izin eksplisit pemilik. Perubahan di luar entry juga tidak boleh menyentuh manajemen posisi/profit yang sudah dikunci tanpa izin.

## Riwayat build

### Workflow build #162 — Lock per-layer POWERFULL weakening trail and execution-distance gate
- Tanggal: 2026-11-27
- Branch: `RAYYAN`
- Commit sumber: `d8e66a135ac574c89c03b95788f4ed9ed0aae520`
- Workflow run ID: `46017348543`
- Workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46017348543
- Standalone EA: **0 errors, 0 warnings**
- Gateway EA: **0 errors, 0 warnings**
- Artifact ID: `15205669509`
- Artifact SHA256: `a17bf1cfa388933e2fc07c2ae95f140cfb8a691ef6e5dd85b5d3e952e64201e1`
- Catatan: kompilasi MetaEditor berhasil dan artifact terunggah. Uji trading demo MT5 tetap perlu dilakukan; hasil compile bukan bukti strategi sudah lulus forward test.

### Workflow run #160 — Revise POWERFULL entry to 1000-point adaptive extreme trailing
- Commit sumber strategi: `772884d5c9d002053ae4dc3d00819879c87f5d65`
- Workflow run ID: `46009449316`
- Standalone EA dan Gateway EA: 0 errors, 0 warnings.
- Artifact ID: `15202736534`
- SHA256 ZIP asli: `016840263c93bdfca6489cf41b21a4d9ef4d75df4ce79a50557e302585884971`
- Catatan: artifact run #160 mendahului revisi #162.

### Workflow run #159 — Dashboard live quote placement
- Commit: `de430774e6296fbf3804fd82321d396a9afbba09`
- Workflow run ID: `46000490694`
- Perubahan: harga realtime MT5 dipindahkan ke bawah status ALGO, rata kanan, font lebih besar dan tebal.

## Tambahan manajemen posisi — dikunci untuk kelanjutan obrolan

**Status: DIKUNCI sebagai tambahan. Seluruh aturan lama tetap berlaku dan tidak boleh diganti, dihapus, atau ditafsirkan ulang.**

### Emergency Close sebelum Profit Lock
- Berlaku hanya untuk posisi LOSS_RESCUE yang peak net profit-nya masih di bawah $2 (Profit Lock belum aktif).
- Projected Net harus positif: lebih besar dari $0 dan kurang dari $2.
- Struktur M5, M15, H1, dan H4 semuanya sudah tidak mendukung arah posisi yang sedang terbuka.
- Jika seluruh kondisi terpenuhi bersamaan, tutup order segera; tidak menunggu adverse-extension tambahan.
- Jalur Early Exit LOSS_RESCUE lama tetap dipertahankan sebagai jalur tersendiri.
- Begitu peak net profit mencapai $2, aturan Profit Lock lama yang berlaku; Emergency Close sub-$2 tidak mengambil alih Profit Lock.

### Aktivasi langsung TREND_HOLD — jalur tambahan
- Jika peak net profit lebih besar dari $2 dan struktur M15, H1, serta H4 searah dengan posisi BUY/SELL, aktifkan TREND_HOLD langsung.
- Profit Lock yang sudah dikunci tetap aktif dan memiliki prioritas close sesuai floor.
- Jalur ini ditambahkan tanpa menghapus atau mengganti jalur pemulihan TREND_HOLD lama (outside peak-to-entry zone, projected net positif, M5+M15 searah).
- Jika syarat tambahan ini tidak terpenuhi, jalur pemulihan lama tetap berjalan seperti sebelumnya.

### Profit Lock — tetap
- Peak $2–<$20: floor 75% (trailing 25%).
- Peak $20–<$50: floor 75%.
- Peak $50–<$100: floor 80%.
- Peak $100–<$200: floor 85%.
- Peak $200–<$500: floor 88%.
- Peak $500+: floor 90%.
- Tidak mengubah mapping, nilai floor, maupun prioritas Profit Lock.

### Batas perubahan dan perlindungan
- Semua aturan POWERFULL entry #162 tetap terkunci.
- Semua aturan LOSS_RESCUE, zona peak-to-entry, hard-loss guard, recovery lama, TREND_HOLD, dan Profit Lock yang sudah ada tetap dipertahankan.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tidak boleh diubah atau dikompilasi.
- Semua perubahan hanya pada `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`, branch `RAYYAN`.
- Catatan ini menjadi pegangan untuk obrolan berikutnya; tidak boleh ada perubahan strategi tanpa izin eksplisit.

### Workflow build #166 — Add pre-lock Emergency Close and direct TREND_HOLD activation
- Build number: #166
- Workflow run ID: `46271416098`
- Workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46271416098
- Branch: `RAYYAN`
- Source commit: `140801e33627ba231b54be0af7306f235cd11e8c`
- Backup source blob SHA: `73440360fc42eaab503fbe73afc67a5537d2aacb`
- Standalone BACKUP EA: **0 errors, 0 warnings**
- Gateway EA: **0 errors, 0 warnings**
- Artifact: `RAYYAN-127-BACKUP-EA`
- Artifact ID: `15313668952`
- ZIP SHA256: `415b2c21fff851034bb5bbbfb8a61742a8397bbe64f2601d55443fbca38f9ebe`
- Perubahan: menambahkan Emergency Close saat Projected Net `>$0` dan `<$2`, peak net masih `<$2`, serta M5/M15/H1/H4 tidak mendukung arah posisi; menambahkan jalur aktivasi langsung TREND_HOLD saat peak net `>$2` dan M15/H1/H4 searah.
- Ketentuan lama Early Exit, recovery TREND_HOLD, entry POWERFULL, Profit Lock, LOSS_RESCUE, dan proteksi EA original tetap dipertahankan.
- Catatan: hasil compile sukses; tetap lakukan forward test di akun demo MT5 sebelum live.

## Revisi panel kontrol MT5 — spread aktual (source only)
- Tanggal: 2026-11-29
- Branch: `RAYYAN`
- Source commit: `3e6837837f4ff222b9e31d51bcb279b42aff646d`
- Backup source blob SHA: `bda2627d54f548152f0e3fbff25f4d90d6ef1fc4`
- Penambahan: nilai SPREAD aktual ditampilkan tepat di bawah harga realtime pada panel dashboard.
- Perhitungan: `(Ask - Bid) / SYMBOL_POINT`, ditampilkan dalam broker points dan diperbarui melalui refresh dashboard.
- Sifat: tampilan/informasi saja; tidak menjadi filter entry, tidak memblokir order, dan tidak mengubah strategi POWERFULL.
- Tata letak: bagian panel di bawah harga realtime digeser secukupnya agar label spread tidak bertumpuk; panel diperluas untuk menjaga seluruh isi tetap terlihat.
- Status: **SOURCE UPDATED ONLY — belum build/compile**. Build #166 tetap artifact terakhir yang berhasil dikompilasi.
- EA original #127 tetap tidak diubah.


## Revisi panel multiframe candle aktual — source-only
- Branch: `RAYYAN`
- Source BACKUP commit: `c550c583b68e6bf78e2242cce2d7e6edfc0619a4`
- Blob SHA BACKUP: `c49f6783123d3f169b0919a73ace53923b964935`
- Basis tampilan spread: revisi Spread #167; guard validasi tick yang aman dari revisi berikutnya tetap dipertahankan.
- Ditambahkan tiga kartu candle aktual: M15, H1, H4; masing-masing hanya candle berjalan (shift 0).
- Setiap kartu menggambar wick, body, garis horizontal Open, angka tick volume aktual, dan batang tick volume.
- Warna candle dan garis Open mengikuti candle berjalan: bullish hijau, bearish merah, doji netral.
- Skala harga setiap kartu menyesuaikan otomatis berdasarkan High-Low candle ditambah padding 18%, agar candle panjang tetap terlihat utuh di area panel.
- Batang volume dinormalisasi relatif terhadap tick volume terbesar di antara tiga candle aktual; angka TV tetap menampilkan nilai tick volume broker yang sebenarnya.
- Penempatan berada di bawah floating P/L; panel existing dipertahankan.
- Perubahan hanya visual/panel BACKUP. Tidak mengubah entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, spread policy, atau manajemen posisi.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tetap dilindungi dan tidak diubah (SHA tetap `eeb24edef340ba11563f5e429be1b348c5df51d0`).
- Status: source diperbarui; kompilasi untuk revisi multiframe belum diverifikasi. Build #167 tetap artifact pilihan sebelumnya sampai build terbaru dikonfirmasi.


## Revisi panel: posisi Live Candle Direction dan harga realtime M5
- Branch: `RAYYAN`
- Source BACKUP commit: `9da9c6c3a2d791b7a8c73a403691589d5e515700`
- Blob SHA BACKUP: `121d1de2289096612bac8baf2625200c5b0622b8`
- Dasar tampilan: multiframe candle M15/H1/H4 yang sudah berhasil dikompilasi pada Build #169.
- LIVE CANDLE DIRECTION dinaikkan ke baris y=78, sejajar dengan label SPREAD.
- Kartu arah M15/H1/H4 dinaikkan 18 px; seluruh bagian panel di bawahnya juga digeser naik 18 px, termasuk statistik, entry, profit/loss, daftar posisi terbuka, floating P/L, dan tiga kartu candle aktual.
- Baris posisi terbuka disesuaikan naik 18 px agar tetap berada dalam area panel.
- Harga realtime di bagian atas sekarang mengambil close candle M5 berjalan (shift 0), yang merepresentasikan Bid berjalan; bila data candle belum tersedia, memakai Bid tick live sebagai fallback. Warna harga mengikuti arah candle M5 aktual.
- Spread tetap dihitung dari Ask-Bid aktual dan bersifat informasi saja, tidak menjadi filter entry.
- Tidak mengubah strategi entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, atau manajemen posisi.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tetap tidak diubah; SHA: `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Build #169 sebelumnya berhasil; kompilasi revisi panel ini menunggu hasil workflow berikutnya.


## Revisi panel: candle aktual M15/H1/H4 dipindahkan ke bagian atas
- Branch: `RAYYAN`
- Source BACKUP commit: `a698ce974c053350a55370255196d9d8de79ff0d`
- Blob SHA BACKUP: `bcff5a602c5810f2e4f22858cd63239b9e890e2d`
- Menghapus tampilan kartu teks LIVE CANDLE DIRECTION M15/H1/H4 dari bagian atas.
- Tiga candle aktual M15/H1/H4 yang sebelumnya berada di bawah floating P/L dipindahkan ke area atas panel, menggantikan kartu arah lama.
- Setiap kartu menampilkan candle berjalan (shift 0), wick, body, garis Open, tick volume, batang volume, serta label arah: `↑ BULLISH` hijau, `↓ BEARISH` merah, atau `— DOJI` netral.
- Ukuran/posisi plot candle disesuaikan agar label arah, candle, dan volume muat di kartu. Judul candle ditempatkan di atas ketiga kartu.
- Bagian bawah tidak lagi menggambar ulang kartu candle. Statistik, entry, profit/loss, daftar posisi, dan floating P/L disusun ulang; jarak lima baris posisi dirapatkan agar tidak menimpa kotak floating P/L.
- Harga realtime M5 dan spread aktual tetap di bagian header. Spread tetap informasi saja.
- Perubahan hanya visual pada BACKUP. Tidak mengubah entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, atau manajemen posisi.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tidak diubah; SHA tetap `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Status: source diperbarui; menunggu hasil kompilasi workflow.


### Workflow build #172 — Top live candle cards with direction arrows
- Build number: **#172**
- Workflow run ID: `46568893318`
- Workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46568893318
- Branch: `RAYYAN`
- Source commit: `a698ce974c053350a55370255196d9d8de79ff0d`
- Backup source blob SHA: `bcff5a602c5810f2e4f22858cd63239b9e890e2d`
- Standalone BACKUP EA: **0 errors, 0 warnings**
- Gateway EA: **0 errors, 0 warnings**
- Artifact: `RAYYAN-127-BACKUP-EA`
- Artifact ID: `15448279524`
- ZIP SHA256: `172dc0fc7598dd2745221d209b29fd71fcd38eeba9089990d61e706ff45dd6fb`
- Perubahan panel: kartu candle aktual M15/H1/H4 dipindahkan ke atas; label arah panah BULLISH/BEARISH/DOJI ditampilkan pada tiap kartu; kartu arah lama dan kartu candle bawah dihapus; daftar posisi dan floating P/L disusun ulang.
- Tidak ada perubahan pada aturan entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, atau manajemen posisi.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tetap tidak berubah; SHA: `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Catatan: compile berhasil; lakukan pemeriksaan visual di chart MT5 dan forward test demo sebelum penggunaan live.


### Workflow build #174 — Align timeframe and direction inside each live candle card
- Build number: **#174**
- Workflow run ID: `46572211738`
- Workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46572211738
- Branch: `RAYYAN`
- Source commit: `884a616b6b5fc54aa43d886c4f43ae8fa7462719`
- Backup source blob SHA: `c5f26df79e8c05b439ec16833193e896e86c22d4`
- Standalone BACKUP EA: **0 errors, 0 warnings**
- Gateway EA: **0 errors, 0 warnings**
- Artifact: `RAYYAN-127-BACKUP-EA`
- Artifact ID: `15450967867`
- ZIP SHA256: `c00c3455e17417ce9d63dfd38bf964d914f988a275c12722369d2bae972debd5`
- Header di atas kartu sekarang hanya bertuliskan `LIVE ACTUAL CANDLES`; daftar M15/H1/H4 di judul atas dihilangkan.
- Di dalam masing-masing kotak, label timeframe M15/H1/H4 sejajar satu baris dengan panah dan arah `BULLISH`, `BEARISH`, atau `DOJI`. Area plot candle tetap berada di bawah baris label tersebut.
- Revisi hanya pada tata letak panel BACKUP. Tidak mengubah entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, atau manajemen posisi.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tetap tidak berubah; SHA: `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Catatan: compile berhasil; periksa tampilan pada chart MT5 dan lakukan forward test demo sebelum penggunaan live.


## Revisi POWERFULL — Tick Volume Extreme Impulse (source revision)
- Branch: `RAYYAN`; perubahan hanya pada `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`.
- Dasar source: Build #174, backup blob SHA `c5f26df79e8c05b439ec16833193e896e86c22d4`.
- Menambahkan pengukur laju Tick Volume M5 candle berjalan berdasarkan perubahan tick volume antar-tick live dan selang waktunya.
- Saat harga memberi respons berlawanan dari kandidat ekstrem dan laju aktivitas Tick Volume berubah, konfirmasi weakening adaptif dapat dipersingkat sampai 2 tick, tetap dibatasi minimum parameter lama.
- Modul Tick Volume hanya boleh mempertahankan atau mempercepat konfirmasi; tidak pernah menambah jarak pullback, menambah syarat wajib, memblokir entry, atau menunggu candle selesai.
- Tidak memakai rata-rata Tick Volume candle sebelumnya, volume minimum, atau referensi candle yang sudah selesai. Jika data Tick Volume live tidak tersedia, aturan weakening POWERFULL yang sudah ada berjalan tanpa perubahan.
- Syarat 1.000 broker points, filter BUY M5 merah + H1 hijau / SELL M5 hijau + H1 merah, konfirmasi weakening adaptif, market order, maksimal lima layer, ekstrem baru dalam candle M5 yang sama, TREND_HOLD, LOSS_RESCUE, dan Profit Lock dipertahankan.
- Tidak mengubah Gateway EA maupun EA original `mt5/Experts/RayyanD1Standalone.mq5`; SHA original tetap `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Build metadata (nomor build, run, commit, dan hasil compile) ditambahkan oleh workflow ke bagian atas `RAYYAN_NOTE.md` di dalam paket artifact.
- Status saat source commit: menunggu kompilasi workflow.


## Build #176 — Persist Tick Volume relief on the same extreme candidate
- Branch: `RAYYAN`; source commit: pending workflow commit metadata.
- Koreksi atas source Build #175: Tick Volume relief sekarang disimpan pada kandidat ekstrem BUY/SELL yang sedang aktif, sehingga tidak hilang pada tick berikutnya.
- Saat aktivitas Tick Volume M5 berubah bersamaan dengan respons harga berlawanan dari ekstrem, relief sampai 2 tick tetap berlaku untuk kandidat tersebut.
- Relief di-reset hanya ketika candle M5 baru dimulai, ekstrem baru menggantikan kandidat lama, atau order berhasil terisi. Relief tidak pernah menaikkan ambang weakening dan tidak menambahkan syarat wajib atau penghalang entry.
- Jika data Tick Volume tidak tersedia, aturan weakening adaptif lama tetap bekerja normal.
- Tidak ada data rata-rata candle sebelumnya, minimum volume, atau penantian candle selesai.
- Seluruh filter entry POWERFULL, 1.000 broker points, market order, maksimal lima layer, entry ekstrem baru pada candle yang sama, TREND_HOLD, LOSS_RESCUE, dan Profit Lock tetap dipertahankan.
- EA original tetap tidak berubah; SHA wajib `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Build #175 dinyatakan superseded untuk instalasi; gunakan artifact Build #176 setelah compile sukses.


## Revisi manajemen posisi — live M15 extreme close + strict TREND_HOLD threshold (source only)
- Tanggal: 2026-12-01
- Branch: `RAYYAN` (tidak membuat branch baru).
- Baseline sebelumnya: Build #176, commit `4f6f5315d4c62fe50a15d061c25123dc4b27aa56`, backup blob SHA `f7e099bcc58785c5913a9a7a3309b3c481d76198`.
- Source commit revisi final: `11a94b479a61179692e2afa39565d7efe54acacb`.
- Backup source blob SHA final: `534347431b33ee58110508352357da3fc4f5c9b7`.
- File yang diubah hanya: `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`.
- EA original `mt5/Experts/RayyanD1Standalone.mq5` tidak diubah; SHA tetap `eeb24edef340ba11563f5e429be1b348c5df51d0`.

### LOSS_RESCUE — emergency close dari candle M15 aktual
- Memeriksa hanya candle M15 yang sedang terbentuk (shift 0), tanpa menunggu candle selesai.
- BUY: candle M15 sedang bearish (live Bid di bawah Open M15) dan jarak Open M15 ke Low M15 mencapai minimal 3.000 broker points.
- SELL: candle M15 sedang bullish (live Bid di atas Open M15) dan jarak Open M15 ke High M15 mencapai minimal 3.000 broker points.
- Jarak dihitung langsung sebagai `(harga ekstrem - Open M15) / SYMBOL_POINT`; ambang 3.000 bersifat inklusif.
- Zona LOSS_RESCUE peak-to-entry memakai batas Open Entry secara inklusif: BUY tetap di zona sampai harga menyentuh Open Entry; SELL juga sampai menyentuh Open Entry. Aturan ini diterapkan pada pemeriksaan aktivasi dan pemeriksaan outside-recovery-zone.
- Saat terpenuhi, mode per posisi langsung diubah ke LOSS_RESCUE lalu EA segera meminta market close. H1/H4 dan konfirmasi M5 tidak dapat memveto atau menunda jalur darurat ini.
- Jika broker menolak close, marker darurat per-ticket dipertahankan dan EA mencoba close kembali pada tick berikutnya; state rebound LOSS_RESCUE tidak boleh mengambil alih atau menunda retry.
- Tidak memakai rata-rata 20 candle, referensi candle historis, volume minimum, atau penantian candle M15 selesai.
- Harga close mengikuti harga pasar yang tersedia dari broker; harga tertinggi/terbaik tidak dapat dijamin karena spread, slippage, dan eksekusi.

### TREND_HOLD — batas peak net harus strictly greater than $2
- Jalur langsung TREND_HOLD tetap mensyaratkan `rescuePeakNet > 2.00` dan struktur M15, H1, H4 semuanya searah posisi.
- Jalur recovery lama juga diselaraskan dari `>= 2.00` menjadi `> 2.00`, sehingga peak tepat `$2.00` tidak dapat mengaktifkan TREND_HOLD melalui jalur lama.
- Tepat `rescuePeakNet == 2.00` tetap LOSS_RESCUE; guard mode awal juga memakai `peakNet <= 2.00`, sehingga tidak ada jalur inisialisasi yang dapat mengaktifkan TREND_HOLD tepat pada $2.
- Peak Net dan Peak Price tidak di-reset saat mode berubah.
- Profit Lock tidak diubah: peak $2–<$20 memakai floor 75% (trailing 25%); setelah itu tier Profit Lock yang telah dikunci tetap berlaku.
- Entry POWERFULL, Tick Volume relief entry, batas layer, filter M5/H1, dan seluruh aturan entry lainnya tidak diubah.

### Status revisi
- **SOURCE UPDATED ONLY — belum build dan belum compile.**
- Tidak ada artifact baru; Build #176 tetap build terakhir yang berhasil dikompilasi.
- Sebelum build, lakukan review source final dan setelah ada perintah build jalankan kompilasi serta verifikasi kedua EA dan integritas original.
- Compile sukses kelak bukan bukti runtime trading telah lulus forward test demo.


## Build #181 — Per-ticket visual Profit Lock TP line (authorized TREND_HOLD/Profit Lock repair)
- Baseline: Build #180, branch RAYYAN, source commit 11a94b479a61179692e2afa39565d7efe54acacb; branch HEAD before this revision 2f02f7859983a761d5c653e8358796c0324ccab8.
- Scope: visual chart rendering only in mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5.
- Replaced the obsolete one-time cleanup routine that deleted legacy RAYYAN_TREND_TP25_ objects without drawing a live Profit Lock guide.
- Each open POWERFULL position on the current chart symbol with an active persisted PW_PROFIT_FLOOR_<ticket> receives its own visible horizontal PROFIT LOCK line and text label, keyed by ticket.
- TP price maps the existing protected net-currency floor to executable Bid (BUY) / Ask (SELL) using OrderCalcProfit slope and the live projected-net value. This includes position volume and broker symbol profit calculation; broker tick-value fallback is used if OrderCalcProfit temporarily fails.
- BUY line is green; SELL line is red. The line is dash-dot, width 2, drawn in front of the chart; tooltip/label shows ticket, protected net floor, and calculated TP price.
- The chart routine refreshes from the existing timer after position management, updates the line as existing floor/price changes, and removes only its own line/label when the ticket is no longer open on the chart symbol or its protected floor is absent. Existing drawings are retained during transient quote/calculation failures.
- Visual routine does not write or modify Profit Lock floor values, tier percentages, peak tracking, close conditions, TREND_HOLD/LOSS_RESCUE state, or entry rules. Profit Lock remains the trading authority; chart line is an informational price projection, not a broker-side TP order.
- EA original mt5/Experts/RayyanD1Standalone.mq5 remains untouched; required original blob SHA: eeb24edef340ba11563f5e429be1b348c5df51d0.
- Compile and artifact status: pending workflow run. Build #180 remains the last verified artifact until this run completes successfully.


## Build #182 — Observation-only Trend Context Analyzer
- Baseline: Build #181, branch RAYYAN, baseline commit 8e5424b5d8fdd90c7c3314bcee50abda0ff3ab34.
- Source revision commit: 64ba5aa91bcfb9198723cd6e5bf81688273a8b25; this note update follows on the same RAYYAN branch.
- Scope: observation and reporting only in mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5.
- Reuses the existing confirmed swing-structure reader for H4, H1, M15 and M5: bullish HH/HL, bearish LH/LL, or unconfirmed/mixed.
- At the first broker-confirmed POWERFULL entry for each position ID, records the four timeframe structures and live candle directions, entry side, price, volume, and context classification: WITH_TREND, COUNTER_TREND, TREND_CONFLICT, or UNCONFIRMED.
- At full position closure (not partial close), appends a CLOSED row with total realized net including profit, swap, commission and fee; identifies broker SL and stop-out reasons separately.
- Writes TREND_CONTEXT_LOG.csv inside the original ON/OFF session folder for that position. Existing entry snapshot is retained across later layers and used for the final outcome row.
- Adds a compact confirmed-swing structure line to the existing MT5 dashboard for H4/H1/M15/M5. Existing live candle cards remain unchanged.
- Adds the trend log reference to the session summary and analysis report.
- Strict isolation: analyzer is called only after broker-confirmed trade transactions. It cannot block, delay, accelerate, reverse, or modify entry orders; it does not change POWERFULL entry conditions, layer limits, SL, Profit Lock, TREND_HOLD, LOSS_RESCUE, M15 emergency close, or any position-management decision.
- EA original mt5/Experts/RayyanD1Standalone.mq5 must remain untouched; required original blob SHA: eeb24edef340ba11563f5e429be1b348c5df51d0.
- Compile and artifact status: pending workflow run. Build #181 remains the last verified artifact until Build #182 compiles successfully and artifact integrity is checked.
- Runtime limitation: compile success will not prove live MT5 display or forward-test behavior; dashboard and CSV output require verification in MT5 demo.

- Final analyzer source hardening commit: 607aa79db379a33de20bae5ed07371131af1d26c (preserves the original first-entry snapshot if a CSV write must be retried; verifies appended row size before marking the record complete; caches dashboard structure reads per timeframe candle to avoid repeated swing scans on every 100 ms refresh).

- Build pipeline commit: 1b47407c66726044930f96cdfae45caee91bfef7. The workflow now includes BACKUP source and RAYYAN_NOTE in its push path filter, compiles Gateway + BACKUP (not the protected original), verifies the original blob SHA, and packages the 7 expected source/binary/log/note files as RAYYAN-127-BACKUP-EA.


## BUILD EA #189 — Standalone BACKUP Expert Log repair
- Nomor build EA: **#189** (melanjutkan #188; bukan nomor workflow GitHub Actions).
- File target: `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`.
- Branch: `RAYYAN` only.
- Source commit: `4e0018425251bfd61f98bf22f6aa54b89673b5d4`.
- Backup source blob SHA: `f0090547fee93f991ae3761cb5af484cd69b1f01`.
- Protected original `RayyanD1Standalone.mq5` blob SHA verified unchanged: `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- GitHub Actions run: **#312**; run ID `46808336191`.
- Workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46808336191
- Standalone BACKUP EA: **0 errors, 0 warnings**.
- Gateway EA: **0 errors, 0 warnings**.
- Artifact: `RAYYAN-127-BACKUP-EA`; artifact ID `15570012180`; ZIP SHA256 `01218fb93656c1112c7e3aaac321f4a493e3c9b80915b8b827b209f396eca1c7`.
- Perbaikan: memperbaiki separator path untuk `RAYYAN_EXPERT_LIVE.txt`, menambahkan validasi path sebelum kompilasi, dan memastikan kedua EA ikut dikompilasi serta log MetaEditor ikut dipaketkan.
- Scope strategi: tidak ada perubahan aturan entry POWERFULL, TREND_HOLD, LOSS_RESCUE, Profit Lock, atau manajemen posisi.
- APK: skipped; bukan bagian build EA ini.
- Catatan: compile sukses bukan bukti forward test/runtime trading. Verifikasi file log saat Algo ON di MT5 demo.


## BUILD EA #190 — Per-session ON/OFF log isolation (log-only)
- Baseline: EA #189; branch `RAYYAN`; baseline branch commit `8ee4ab0a4bebb8de1c7f3c1f520f0ba4f2f45036`.
- Source commit: `c00cbac696aa4e5a98021c40edde156d0d2f550b`.
- Backup file: `mt5/Experts/RayyanD1Standalone_127_BACKUP.mq5`.
- Backup source blob SHA: `2808dea19d14e0cb7ffe62b8fa63bd88dca0892c`.
- Scope: reporting/session management only. POWERFULL entry, candle filters, layer rules, SL, TREND_HOLD, LOSS_RESCUE decisions, Profit Lock and position management are unchanged.
- Every Algo Trading ON session receives a persistent sequence suffix in its session ID/folder, preventing same-second ON/OFF cycles or a reset terminal sequence from reusing an earlier session folder.
- Session state is polled on every 50 ms timer event and on every standalone market tick; the previous one-second polling gate is removed. ON/OFF transitions write SESSION_START/SESSION_END to the matching `RAYYAN_EXPERT_LIVE.txt`.
- Open POWERFULL positions are remapped to the new session when Algo Trading turns ON. Their Expert Live, LOSS_RESCUE monitor, LOSS_RECORDER, ENTRY_CANDLE_LOG, TREND_CONTEXT_LOG and OPEN_POSITIONS output is written under that session folder. LOSS_RESCUE logging does not fall back to a shared root CSV.
- Workflow: `rayyan-build.yml`; compiles Gateway and standalone BACKUP only. Protected original SHA remains `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- GitHub Actions workflow run: **#316**; run ID `46830865846`; status **success**.
- MetaEditor: Standalone BACKUP EA **0 errors, 0 warnings**; Gateway EA **0 errors, 0 warnings**.
- Artifact: `RAYYAN-127-BACKUP-EA`; artifact ID `15580780019`; ZIP SHA256 `6519728b86a4b811613dc70eda389977d30d863663b581f4d3099fa38fa5d7d2`.
- Workflow commit (validation regex correction): `b3108a0da12dc98bebdd17012f2be22fbbe52a64`.
- Compile success confirms syntax/build only; session separation still requires runtime verification in MT5 demo by toggling Algo Trading OFF then ON and checking that a new `SESSION_<timestamp>_<sequence>` folder is created each time.


## BUILD EA #191 — RayyanM15_entry (M15 entry experiment)
- Baseline entry source: EA #190 standalone BACKUP, branch `RAYYAN`; M5 baseline backup blob SHA remains `2808dea19d14e0cb7ffe62b8fa63bd88dca0892c`.
- New experimental source: `mt5/Experts/RayyanM15_entry.mq5`; source implementation commit: `824b19c5a0049ac962de9b5ac9b76a3e7c3ec0d9`; latest source blob SHA: `ff1c7c3a4e3bb135656450539005c1bde2945711`.
- H4 is the primary direction filter; H1 must confirm the same direction. Both use the exact EA #190 confirmed swing method: two closed candles on each side of a swing pivot; compare the latest two swing highs and lows. HH+HL = bullish; LH+LL = bearish; mixed/unconfirmed = no new entry.
- M15 is the entry timeframe: BUY requires a live red M15 candle and uses its current Low extreme; SELL requires a live green M15 candle and uses its current High extreme. Entry trail, same-candle layer tracking, 1,000-point Open-to-extreme activation, adaptive weakening, and live tick-volume impulse are migrated to M15.
- M5 is removed from the M15 entry function and trigger path. M5 remains in the unchanged position-management path so TREND_HOLD, LOSS_RESCUE and related existing management behavior are preserved.
- M5 baseline file remains separate and unchanged; protected original `RayyanD1Standalone.mq5` SHA remains `eeb24edef340ba11563f5e429be1b348c5df51d0`.
- Compilation and artifact status: SUCCESS. Gateway, M5 baseline #190 and RayyanM15_entry compiled with 0 errors and 0 warnings in GitHub Actions workflow run #319 (run ID 46838595305). Artifact: RAYYAN-M5-M15-ENTRY-EA; artifact ID 15583811102; ZIP SHA256 6d3d10715d251b362788ac0817920583077df57dd2f4f2ae861a8745a5b4d30c; size 1,103,206 bytes. Workflow commit: c999c3450cefef9baa3f8f6d9d27aaa5a65845a0. Runtime/forward testing in MT5 demo remains pending.


## BUILD EA #192 — M15 layer 2+ live wick-extreme entry and duplicate-price guard
- Baseline: EA #191, branch `RAYYAN`; M15 source blob SHA `ff1c7c3a4e3bb135656450539005c1bde2945711`.
- Target file: `mt5/Experts/RayyanM15_entry.mq5` only; the M5 BACKUP #190 source, FIB STRUCTURE EA and protected original #127 are not modified.
- Layer 1 keeps the existing adaptive weakening confirmation from the qualified M15 extreme.
- Layer 2–5: after the existing 1,000 broker-point Open-to-extreme qualification and unchanged H4/H1 confirmed-swing + live M15 candle-color filters, entry is triggered on the live tick that prints a strictly newer same-side M15 wick extreme. BUY reacts to a new live Bid Low and sends a market BUY at Ask; SELL reacts to a new live Bid High and sends a market SELL at Bid. It no longer waits for a pullback/weakening trail on layers 2+.
- A same-side layer is rejected when the proposed executable quote is within half a tradable tick of any existing same-side POWERFULL position's open price. The next qualifying distinct extreme/price is required; no duplicate same-price layer is intentionally sent.
- Market orders remain in use. Exact fill at the historical wick price cannot be guaranteed because BUY executes at Ask and broker spread/slippage apply.
- Preserved: H4/H1 swing consensus, M15 candle-color direction, 1,000-point qualification, five-layer cap, multiple new extremes in one M15 candle, and unchanged M5 position-management path (TREND_HOLD/LOSS_RESCUE).
- EA #191 remains the prior compiled baseline until this revision compiles successfully. Original #127 SHA remains `eeb24edef340ba11563f5e429be1b348c5df51d0`; M5 BACKUP #190 SHA remains `2808dea19d14e0cb7ffe62b8fa63bd88dca0892c`.
- Compilation and artifact status: SUCCESS. Gateway EA, M5 baseline #190 and RayyanM15_entry #192 all compiled with 0 errors and 0 warnings in GitHub Actions workflow run #320 (run ID 46882884383).
- Source commit: `16281d95aa9d8c39ca62c45791cd854619e62a24`; M15 source blob SHA: `978c0331df01804930b97301c700dccf37316539`.
- GitHub Actions workflow: https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46882884383
- Artifact: `RAYYAN-M5-M15-ENTRY-EA`; artifact ID `15603653456`; ZIP SHA256 `539db4341a770c7b19a0a822356e9189864e9409ace8a49b36fec61f5992c452`; size 1,104,234 bytes.
- Runtime/forward testing in MT5 demo remains pending.


## SOURCE REVISION EA #193 — M15 cross-candle loss-zone layer continuation (NOT BUILT)
- Baseline: EA #192; branch `RAYYAN`; baseline M15 source blob SHA `978c0331df01804930b97301c700dccf37316539`.
- Target: `mt5/Experts/RayyanM15_entry.mq5` only. No build, compile, or workflow run was started, per user's explicit instruction.
- Layer 1 retains the existing 1,000 broker-point M15 Open-to-extreme qualification and adaptive weakening confirmation.
- Layer 2–5 can continue after an M15 candle change. The live M15 candle must remain adverse (BUY red / SELL green), H4/H1 confirmed structure must remain aligned, a layer slot must be available, and the tick must be at the live wick extreme.
- Each later layer must improve on the most recently filled same-side position: executable BUY Ask must be at least half a tradable tick below the latest BUY open; executable SELL Bid must be at least half a tradable tick above the latest SELL open. This ensures progressive better pricing and prevents same-price or worse-price layers.
- For layer 2+, the 1,000-point distance from the new candle's Open is no longer required; price improvement against the previous same-side fill is the continuation threshold. The original 1,000-point rule remains unchanged for layer 1.
- Preserved: five-layer cap, no mixed-direction basket, market orders, duplicate-price guard, H4/H1 structure filter, M15 candle-colour filter, and M5 position-management path. No M5 source file, FIB STRUCTURE EA, or protected original #127 was modified.
- This M15 entry revision was carried forward into EA #194. The combined EA #194 build compiles the current RayyanM15_entry source; see the EA #194 compile metadata below.


## SOURCE REVISION EA #194 — MT5 dashboard aligned to M15
- Branch: `RAYYAN` only.
- Source commit: `ce727de4c6b866f87fdb051ea12c20b3b18962e3`.
- M15 source blob SHA: `26eb35c217705bc6c272915468587cfae27dbbdf`.
- Target: `mt5/Experts/RayyanM15_entry.mq5` only.
- Header price now displays the newest live MT5 Bid tick directly; it no longer uses the M5 candle close or a cached candle close. The price color follows the live M15 candle direction.
- The visible chart candle countdown now follows the current M15 candle (15-minute cycle), not M5.
- Dashboard confirmed-swing summary now shows H4, H1 and M15 only; the M5 swing item has been removed from the M15 dashboard.
- The existing live candle cards M15/H1/H4, spread display, positions, statistics and all other dashboard fields remain intact.
- Strict scope: presentation/timeframe display only. M15 entry logic from #193, H4/H1 entry filters, layers, market execution, M5 position-management path, TREND_HOLD, LOSS_RESCUE and Profit Lock are unchanged. No M5 BACKUP file, FIB STRUCTURE EA, or protected original #127 was edited.
- Workflow may run automatically because the M15 source path is included in the repository's push trigger. Compile/runtime status must be checked from the resulting Actions run; source update alone is not proof of compilation or live display behavior.

## SOURCE REVISION EA #195 — Per-layer dynamic TP1 / TP2
- Branch: `RAYYAN` only.
- Base: EA #194 M15 source; target file remains `mt5/Experts/RayyanM15_entry.mq5` only.
- Retire the legacy NET Profit Lock system ($2–$20 and stepped higher floors). Remove any persisted legacy floor while managing positions.
- Each individual position/layer remains under LOSS_RESCUE until its own projected net profit reaches +$3 and confirmed M15, H1 and H4 structures all support its direction. The +$3 activation price is calculated per ticket with `OrderCalcProfit()`, using actual volume and broker symbol specifications.
- After activation, TP1 follows the best favorable executable price and closes on a 35% retracement of the entry-to-peak price movement. TP2 trails 1.5 configured pip-size units ahead of live executable price; it freezes at its last displayed level and requests a market close when live M15 momentum weakens together with H4/H1/M15 structure or dynamic swing support/resistance failure.
- TP1 and TP2 have separate visible chart lines and labels for every active layer. The lines are virtual EA guides, not broker-side pending/TP orders.
- Preserve the M15 entry strategy, H4/H1 entry filters, five-layer limit, market execution, and existing LOSS_RESCUE handling before TP activation. Preserve M5 BACKUP #190, FIB STRUCTURE EA, and protected original #127 unchanged.
- Source commit: `fd23d9470c961696795e0abcaf8e2881f22525da`.
- M15 source blob SHA: `2602fdf7f02171d2b26e5be9f17c5f73a576a2d1`.
- Compilation: Gateway, M5 BACKUP #190, and M15 EA #195 each compiled with 0 errors and 0 warnings.
- EA artifact: `RAYYAN-M5-M15-ENTRY-EA`, artifact ID `15616578191`, ZIP SHA256 `29ad2a914bd79bcaf35ac5a6325c341b997055479f2d7d04195828bb0a3584ad`, size 1,109,169 bytes.
- Build package verified from GitHub Actions; Android APK job was skipped (EA-only build).
- Runtime/forward testing in MT5 demo remains pending after compilation.


## SOURCE REVISION EA #196 — TP2 fixed $1.50 price distance + visible dynamic support/resistance
- Branch: `RAYYAN` only; target EA file: `mt5/Experts/RayyanM15_entry.mq5`.
- Baseline: EA #195 source blob `2602fdf7f02171d2b26e5be9f17c5f73a576a2d1`.
- TP2 trailing offset is corrected from 1.5 configured pip-size units to a fixed **$1.50 XAUUSD price distance** from the live executable quote. The same fixed distance is used at TP activation, during trailing, and on the chart label. No pip-size multiplication remains in TP2 distance calculation.
- TP2 continues to trail while live M15 momentum and confirmed structure support the position. When momentum weakening and structure deterioration are jointly confirmed, TP2 freezes at its last guide price and requests market close immediately; it does not wait for price to touch the guide.
- Added visible chart lines and price labels for dynamic M15/H1/H4 swing support and resistance. Levels are recalculated from the newest confirmed swing pivots on closed candles; they remain TP2 confirmation references, not entry filters. The existing TP2 structure-break logic continues to read dynamic levels on M15/H1/H4.
- TP1, +$3 per-layer activation via OrderCalcProfit, H4/H1/M15 activation alignment, entry rules, five-layer cap, LOSS_RESCUE before activation, and all other agreed TP conditions are otherwise preserved.
- M5 BACKUP #190, FIB STRUCTURE EA and protected original #127 remain untouched.
- Source compile and artifact verification: pending.


## SOURCE REVISION EA #197 — TP2 $1.50 + TP chart guides + remove Harmonic/Fibonacci
- Branch: `RAYYAN` only; source: `mt5/Experts/RayyanM15_entry.mq5`.
- Baseline: EA #196 source revision; this revision corrects its compile errors (duplicate dynamic S/R declarations and obsolete TP chart pipSize reference).
- TP2 uses a fixed **$1.50 XAUUSD price distance**, not 1.5 pip-size units. It trails while momentum and confirmed structure support the trade; when both momentum weakening and structure deterioration are confirmed, the guide freezes and requests market close immediately.
- Dynamic support/resistance swing levels for M15/H1/H4 remain visible on the chart and are used for TP2 confirmation, not as entry filters.
- TP1/TP2 chart guides are now thick, colored, foreground lines with bold price labels. BUY: TP1 green, TP2 blue. SELL: TP1 red, TP2 orange. Each active position/layer has its own lines and labels.
- Removed Harmonic Pattern detection/drawing, Fibonacci object/zone drawing, inputs, refresh timers, and update calls from this EA. On initialization, the EA also deletes leftover chart objects created by its older Harmonic/Fibonacci overlays. No new Harmonic/Fibonacci drawings are created.
- TP1 35% retracement, per-layer +$3 activation via OrderCalcProfit, H4/H1/M15 alignment, M15 entry rules, five-layer cap, and LOSS_RESCUE before activation are preserved.
- Protected original #127, M5 BACKUP #190 and FIB STRUCTURE EA remain untouched.
- Compile and package verification: SUCCESS. Gateway, M5 BACKUP #190 and RayyanM15_entry EA #197 each compiled with 0 errors and 0 warnings.

### Required build report format for every future EA build
MetaEditor confirms these three files compiled:

| File | Result |
|---|---|
| Gateway EA | 0 errors, 0 warnings |
| M5 BACKUP #190 | 0 errors, 0 warnings |
| RayyanM15_entry #EA_NUMBER | 0 errors, 0 warnings |

EA package uploaded: [Download EA package](ARTIFACT_URL)
Source: [RayyanM15_entry.mq5](SOURCE_URL)
Source commit: `SOURCE_COMMIT`
SHA256 package: `PACKAGE_SHA256`


## EA BUILD REPORT #197 — SUCCESS

MetaEditor confirms these three files compiled:

| File | Result |
|---|---|
| Gateway EA | 0 errors, 0 warnings |
| M5 BACKUP #190 | 0 errors, 0 warnings |
| RayyanM15_entry #197 | 0 errors, 0 warnings |

EA package uploaded: [Download EA package](https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/actions/runs/46913690576/artifacts/15623717298)
Source: [RayyanM15_entry.mq5](https://github.com/iantaurus2000-lab/XAUUSD-Scalping-V4/blob/fe6c35608a4f718a277fd2602453228e2be86d8a/mt5/Experts/RayyanM15_entry.mq5)
Source commit: `fe6c35608a4f718a277fd2602453228e2be86d8a`
SHA256 package: `af73437f99850deb1e48102abeb54635e5bbf4edb4d2eb85253e77491cb3115f`

GitHub uploaded-artifact ZIP digest: `2bbe365e8bc90668ed2042e90e359e90014cdc11afe0c202bb09711ecd51d194`
Runtime/forward testing in MT5 demo remains pending. Android APK build skipped (EA-only build).
