# REVIEW LOGIKA ENTRY — POWERFULL M15 (Build #201, pasca-penghapusan trigger 7000)

> **Lingkup:** HANYA logika entry `powerTryD1ExtremeEntry` (kini baris 3111–3560, di dalam marker
> `BEGIN LOCKED` baris 3110) + helper yang dipanggungnya + jejak riwayat commit file yang sama.
> **Dasar izin:** perintah pemilik 2026-12-04 — *"saya izinkan kamu perbaiki logika entry: saya minta
> review biar kita revisi."* Dokumen ini = tahap REVIEW. **Tidak ada source yang diubah pada tahap ini.**
> **Metode:** baca ulang penuh 450 baris fungsi (5 chunk) + pelacakan semua helper + pembedahan
> riwayat commit GitHub untuk menentukan niat terkunci (98445dfb → a4bfe2ce → 04a46744 → b06d6bf5).

---

## 1. Peta alur entry saat ini (verifikasi baris per baris)

| # | Tahap | Baris | Status audit |
|---|---|---|---|
| 1 | Switch modul `EnablePowerfullExtremeOpenEntry` (OFF = entry mati, posisi tetap dikelola) | 3118–3126 | ✔ benar |
| 2 | Blackout 40 detik terakhir M15 (`candleElapsed>=860 && <900`); `barTime` = open candle M15 live dari pemanggil | 3128–3135; caller 4515–4521 | ✔ benar (High/Low candle diperluas `tick.bid` — wick live akurat) |
| 3 | `DemoOnly` fail-closed | 3137–3142 | ✔ benar |
| 4 | Geometri point/tick; spread hanya informasi | 3144–3150 | ✔ benar |
| 5 | Konsensus struktur H4+H1 (`powerCachedConsensusStructure`; cache per-bar H1/H4, wajib SERIES_SYNCHRONIZED + ≥20 bar; usang → 0 → WAIT) | 3152–3168; def helper 3946–3960 | ✔ benar, fail-closed |
| 6 | Config SL fail-closed (`PowerfullStopLossPips>0` && `StandalonePipSize>0`) | 3169–3175 | ✔ benar |
| 7 | Wajib hedging bila maxLayers>1; hitung buyN/sellN/total; cap clamp 1..5; larangan basket dua arah | 3177–3213 | ✔ benar |
| 8 | Validitas data candle M15 | 3215–3219 | ✔ benar |
| 9 | Trail ekstrem: reset per bar; ekstrem distinct lintas-candle via `powerMomentumLastBuyLow/SellHigh`; layer 1 = kualifikasi 1000 point Open→ekstrem; layer 2+ = kontinuation (harga lebih baik ≥0,5 tick + arming di wick live) | 3221–3256 | ✔ benar (lihat EL-1 untuk gate warna di 3244/3246) |
| 10 | Weakening adaptif: `ceil(range×0,25% / tickSize)` clamp 1..4 | 3258–3263 | ✔ benar |
| 11 | TV relief: rate tick-volume antar-tick live; respons counter-price + perubahan aktivitas ≥10% → mempendek trail maks 2 tick, tidak pernah memblokir | 3265–3325 | ✔ mekanisme benar (lihat EL-1: tanpa gate warna) |
| 12 | `buyReady`/`sellReady` + suppress sisi lawan | 3335–3358 | ⚠ EL-1 (teks) — gate warna di 3345/3350 |
| 13 | Duplicate-price guard ±0,5 tick vs semua layer side sama → `D1_LAYER_PRICE_DUPLICATE` | 3381–3410 | ✔ benar |
| 14 | SL pip: `powerBuildPipStopLoss` (align tick, toleransi 0,01, cek STOPS_LEVEL; gagal = blokir tanpa melebarkan) | 3412–3421; def 3079–3108 | ✔ benar |
| 15 | Filling mode: FOK → IOC → blokir bila MARKET-execution tanpa keduanya | 3423–3432 | ✔ benar |
| 16 | Pre-check margin penuh `OrderCheck` (tolak bila retcode gagal / margin_free invalid/negatif) | 3434–3463 | ✔ benar, fail-closed |
| 17 | Kirim market order (magic 4104451, SL dari pip, deviasi dari config tervalidasi 0..10000) | 3465–3478 | ✔ benar (catatan EL-5: lot dinormalisasi? belum) |
| 18 | Verifikasi SL pasca-fill + koreksi `PositionModify` bila meleset >0,5 tick | 3480–3512 | ⚠ **EL-2 (bug tiebreak)** |
| 19 | Konsumsi ekstrem HANYA setelah fill terkonfirmasi (DONE/PLACED/DONE_PARTIAL); gagal = tidak dikonsumsi → boleh retry | 3514–3527 | ✔ benar |
| 20 | Log `D1 OPEN-EXTREME ENTRY OK` + status; cabang gagal = Print+status saja | 3528–3560 | ⚠ EL-4 (retry tanpa jeda), EL-6 (teks) |

Token guard CI: seluruh token wajib hadir (`powerCachedConsensusStructure(index,symbol)`, `PERIOD_M15`,
`powerM15EntryLastTickMs`, `buyLayerPriceImproved/sellLayerPriceImproved`,
`buyLayerContinuationAtWick/sellLayerContinuationAtWick`, `buyWickWeakening/sellWickWeakening`,
`D1_LAYER_PRICE_DUPLICATE`) ✔; token terlarang `buyLayerExtremeNow/sellLayerExtremeNow` absen (grep=0) ✔.

---

## 2. TEMUAN & USULAN REVISI (semua MENUNGGU KEPUTUSAN ANDA)

### EL-1 — "Gate warna M15" berstatus HIBRID: kode vs komentar vs riwayat tidak konsisten
**Bukti riwayat (pembedahan diff commit, file yang sama):**

| Commit | Tanggal (UTC) | Yang dilakukan pada gate warna `entryM15Direction` |
|---|---|---|
| (sebelumnya, era #198) | — | Gate warna ADA di mana-mana: "BUY = live M15 RED at its Low extreme; SELL = GREEN at its High" + blok wait DOJI `M15_WAIT_M15_COLOUR` |
| `98445dfb` "Remove M15 candle color as entry filter" | 12-03 05:33 | MENGHAPUS warna dari: wait-DOJI, continuation, TV-response, relief-gate, `buyReady`, `sellReady`. Menambah komentar "color is informational only" + "NOT an entry filter" |
| `a4bfe2ce` "Match #198 layer entries to #191 adaptive weakening trail" | 12-03 07:11 | Menambah `buyWickWeakening/sellWickWeakening` ke ready (tanpa warna) |
| `04a46744` "Keep #198 layer continuation; use weakening trigger for all entries" | 12-03 07:17 | **MEMASUKKAN KEMBALI** warna ke `buyReady/sellReady` (3345/3350) + continuation (3244/3246) — **TAPI TIDAK** ke TV-response (3302/3304) & relief |
| `147e7704`, `b06d6bf5` | 12-03 08:07/08:18 | Chart saja; tidak menyentuh entry |

**Kondisi sekarang (yang shipped di #200 & #201 — source identik):**
- `buyReady` WAJIB candle M15 live RED (`entryM15Direction<0`, 3345); `sellReady` WAJIB GREEN (3350).
- Continuation layer 2+ juga bergate warna (3244/3246).
- **TV-response & relief TIDAK bergate warna** (3302/3304) — warisan 98445dfb yang tidak dikembalikan 04a46744.
- Tiga teks masih mengklaim warna bukan filter: komentar 3155, komentar 3336, **teks status dashboard 3362** (terlihat pengguna).

Jadi kode saat ini = **hibrida**: bukan #198 penuh (warna di mana-mana), bukan tanpa-warna penuh (niat 98445dfb).

**Tiga opsi konsisten — pilihan Anda:**
- **Opsi A — "#198 penuh" (kode nyaris benar):** kembalikan gate warna ke TV-response + relief (3302–3304 & 3312–3320, ~4 baris) + betulkan 3 teks. Efek perilaku: relief TV hanya aktif saat warna selaras → entry sedikit lebih selektif (relief memendekkan trail = mempercepat entry; tanpa gate warna, relief bisa aktif di candle berlawanan arah).
- **Opsi B — "warna bukan filter" (niat 98445dfb penuh):** cabut `entryM15Direction` dari 3345/3350/3244/3246 (4 kondisi; NAMA variabel `buyLayerContinuationAtWick/sellLayerContinuationAtWick` HARUS tetap — token guard). Efek perilaku: BUY bisa fire di candle GREEN/DOJI — disiplin dip-buying-hanya-saat-merah hilang; frekuensi entry naik.
- **Opsi C — kode apa adanya (minimal, NOL perubahan perilaku):** hanya betulkan 3 teks (3155, 3336, 3362) agar menggambarkan fakta: "BUY wajib candle M15 merah & SELL hijau untuk kesiapan entry + kontinuation; TV-relief tidak digate warna".

**Rekomendasi saya: C** untuk siklus build ini (nol risiko perilaku; teks jujur), dengan **A** bila Anda menghendaki #198 penuh. **B** hanya bila Anda memang ingin membatalkan disiplin warna — itu perubahan perilaku entry, bukan koreksi.
(Dalam semua opsi: `entryM15Direction` BUKAN token guard wajib/terlarang — aman diubah; tidak ada token M5 yang menyentuh.)

### EL-2 — BUG: tiebreak verifikasi SL pasca-fill bisa menimpa SL layer salah (3483–3500)
- **Masalah:** ticket "terbaru" dipilih via `if(openedMs>=newestPositionMs)` (3491). Bila dua posisi side sama punya `POSITION_TIME_MSC` identik (fill beruntun dalam milidetik yang sama, atau granularitas jam broker kasar), posisi yang menang = yang TERAKHIR di-iterasi (indeks pool terkecil = layer TERLAMA). `PositionModify(verifiedTicket,…)` (3499) lalu bisa **menimpa SL layer lama** dengan SL layer baru.
- **Usulan perbaikan (deterministik, bebas clock):** snapshot ticket side sama SEBELUM kirim (array kecil, ~5 entri); setelah fill terkonfirmasi, verifikasi = ticket side sama yang TIDAK ada di snapshot; fallback logika "terbaru" hanya bila snapshot gagal (edge partial-fill). ±10 baris, di dalam marker LOCKED — cakupan izin "perbaiki logika entry" Anda; kode persis akan saya tunjukkan sebelum diterapkan.
- **Dampak guard:** tidak menyentuh token wajib; tanpa M5. Aman.

### EL-3 — Parameter mati `askHigh`/`askLow` (signature 194–197 & 3111–3115; pemanggil 4520–4521 mengoper `tick.ask,tick.ask`)
Tidak pernah dibaca di badan fungsi. Opsi: (a) hapus dari prototype+definisi+pemanggil (kosmetik, nol perilaku); (b) biarkan. (Mengisi mereka dengan tracking ask-extreme = FITUR BARU — bukan usulan saya, butuh perintah terpisah.)

### EL-4 — Retry entry tanpa jeda saat gagal (cabang 3552–3560)
Saat retcode bukan fill: hanya Print+status; trail tetap armed → tick berikutnya (timer 50 ms) Mengirim ulang OrderCheck+OrderSend. Saat broker outage/pasar tutup: spam log + banjir request. **Usulan:** cooldown gagal per-side (mis. 2000 ms) sebelum attempt berikutnya — kelayakan retry TIDAK diubah, hanya iramanya. Perubahan timing → keputusan Anda (satu keluarga dengan temuan K di review umum).

### EL-5 — Lot tidak dinormalisasi ke `SYMBOL_VOLUME_STEP` (3369–3377)
Range tervalidasi (min/max) tetapi nilai seperti 0.155 pada step 0.01 tidak di-snap → broker menolak (invalid volume) → pemicu rantai EL-4. **Usulan defensif:** normalisasi lot ke step sebelum kirim; bila hasil < minLot → `BLOCKED_LOT`. Hanya berdampak pada config lot salah.

### EL-6 — Kosmetik: teks status "max five layers" hardcoded (3362)
Padahal cap berasal dari config (clamp 1..5). Perbaiki menjadi nilai cap aktual. Nol perilaku. (Digabung dengan perbaikan teks EL-1.)

### EL-7 — Komentar input basi "M5" (baris 18 & 19)
"…live M5 Open-to-extreme…" padahal modul M15 (warisan fork baseline #190). Koreksi komentar saja; di luar slice guard (bagian input).

---

## 3. Yang sudah saya verifikasi BENAR (tidak ada tindakan)

Blackout 860–900 dtk + sumber `barTime`; cache konsensus fail-closed (tak sinkron/usang → WAIT); kualifikasi 1000-point hanya untuk kandidat (tidak diperiksa ulang saat eksekusi — sesuai komentar 3331–3333, memang by design); ekstrem distinct lintas-candle dikonsumsi hanya pada fill terkonfirmasi (3514–3527) sehingga entry gagal boleh retry; reset trail per bar; relief TV maks 2 tick dengan floor `PowerfullWeakeningMinTicks`; suppress sisi lawan (3357–3358) + guard basket dua arah (3209–3213); cap clamp 1..5; duplicate guard ±0,5 tick; OrderCheck margin penuh; filling-mode block; DemoOnly; SL pip fail-closed; `powerBuildPipStopLoss` (align tick + STOPS_LEVEL); deviasi tervalidasi 0..10000 (2653) / 0 di standalone; token guard lengkap & token terlarang absen.

---

## 4. Dampak terhadap guard CI per usulan

| Item | Di dalam slice guard (3111→3562)? | Token terdampak | Risiko guard |
|---|---|---|---|
| EL-1A/B/C | Ya (3244–3362) | Tidak ada token wajib dihapus; nama continuation dipertahankan | Rendah/none |
| EL-2 | Ya (3483–3500) | Tidak ada | None (tanpa M5) |
| EL-3 | Ya (signature) + prototype 194 | Tidak ada | None |
| EL-4 | Ya (3552–3560) | Tidak ada | None |
| EL-5 | Ya (3369–3377) | Tidak ada | None |
| EL-6/EL-7 | EL-6 ya (3362); EL-7 tidak (input) | Tidak ada | None |

## 5. Yang saya butuhkan dari Anda

1. **EL-1:** pilih **A**, **B**, atau **C** (rek.: C, atau A bila Kehendak #198 penuh).
2. **EL-2:** ya/tidak (saya tunjukkan kode persisnya sebelum diterapkan).
3. **EL-3, EL-4, EL-5, EL-6, EL-7:** ya/tidak per item.

Setelah keputusan: satu commit per item yang disetujui (hanya `RayyanM15_entry.mq5`), lalu build mengikuti perintah Anda (nomor build & strategi branch — menunggu instruksi; penghapusan 7000 yang sudah dieksekusi juga masih belum di-commit).

---

## 6. Log Keputusan (pemilik, 2026-12-04)

- **EL-1 → Opsi C: DIEKSEKUSI.** Tiga teks (komentar 3155, komentar 3336–3338, teks status dashboard 3361) kini jujur: warna M15 adalah syarat entry (BUY=candle merah, SELL=candle hijau). Nol perubahan perilaku.
- **Saran 2 (jalur entry baru — sentuhan wick): DIEKSEKUSI** atas perintah "terapkan saran 2". BUY/SELL kini boleh terbuka bila harga live berada dalam 0,5 tick dari low/high candle M15 aktual **tanpa menunggu pantulan weakening**; jalur weakening lama tetap sebagai alternatif. Layer 1 tetap wajib ekstrem distinct ≥1000 point; layer 2+ tetap wajib harga lebih baik. Semua gerbang lain (warna, struktur H4+H1, cap, guard duplikat, SL, margin) tidak berubah. Log entry kini membedakan `WICK_TOUCH_AT_LIVE_EXTREME`.
- **Saran 1 (weakening kunci 1 tick): TIDAK diterapkan** — tidak dipilih pemilik.
- **EL-2, EL-3, EL-4, EL-5, EL-7: masih menunggu ya/tidak.**
- Build: seluruh perubahan (penghapusan 7000 dua file + Opsi C + Saran 2) dikemas ke build **#202**.
- **Aturan permanen (pemilik, 2026-12-04):** tidak ada branch selain RAYYAN; semua build EA harus mendarat di RAYYAN; link pemantauan build diberikan kepada pemilik.
- **EL-2, EL-3, EL-4, EL-5, EL-7: YA (kelima item disetujui) dan DIEKSEKUSI** dalam build **#203**:
  - EL-2: snapshot ticket posisi side sama SEBELUM kirim; verifikasi SL pasca-fill memakai ticket yang tidak ada di snapshot (deterministik, tanpa tiebreak stempel waktu); logika lama hanya fallback edge partial-fill.
  - EL-3: parameter mati `askHigh`/`askLow` dihapus dari prototype, definisi, dan pemanggil (nol perilaku).
  - EL-4: cooldown retry 2000 ms per sisi setelah order ditolak; kelayakan retry tidak berubah, hanya iramanya.
  - EL-5: lot dibulatkan ke `SYMBOL_VOLUME_STEP` broker sebelum kirim; hasil di luar min/max → `BLOCKED_LOT` (fail-closed).
  - EL-7: komentar basi "M5" di baris 18–19 dikoreksi menjadi M15. Baris 22 dibiarkan (teks historis setting lama, di luar scope yang disetujui).

## 7. Perubahan Manajemen #204 (perintah pemilik, 2026-12-04)

- **LOSS_RESCUE DIHAPUS total** dari `RayyanM15_entry.mq5`: mekanisme, fase rebound, early exit, CSV monitor, dan gerbang aktivasi +$3 beserta penyelesaian harganya.
- **"Profit lock $3–$20"**: gerbang +$3 hilang bersama LOSS_RESCUE; floor bertingkat $2–$20 memang sudah diredaksi build sebelumnya (sisa field config pasif tanpa efek). Tidak ada profit lock yang tersisa.
- **TREND_HOLD aktif langsung** setelah layer terisi (tanpa gate). TP1 (retrace 35% dari puncak) dan TP2 (trail $1.50 + beku/close saat momentum M15 melemah dan struktur gagal) langsung dinilai — baru bertindak jika harga sudah bergerak searah posisi.
- **Close defensif baru (pemilik memilih opsi C):** struktur M15 terkonfirmasi tidak mendukung posisi + harga berbalik dari puncak yang menguntungkan + projected net MASIH positif → close saat itu juga. Jika net sudah negatif → aturan ini tidak bekerja; broker SL dan HARD LOSS GUARD tetap proteksi kerugian terakhir.
- **Logika entry TIDAK berubah**: slice `powerTryD1ExtremeEntry`…`powerClosedDealStats` identik byte-dengan-#203. Weekend close, broker SL, HARD LOSS GUARD, dan TP1/TP2 internal tidak diubah.

## 8. Gerbang Struktur M15 #205 (perintah pemilik, 2026-12-04)

- **Pemilik mengonfirmasi** (balasan "lanjut proses build EA"): **Opsi V** — level "pending order" tetap virtual (EA memegang level; market order saat harga menyentuh ekstrem + konfirmasi; bukan pending order literal di broker) — mekanisme jalur sentuhan-wick #202 dan pelemahan yang sudah ada; plus gerbang tiga timeframe.
- **Gerbang baru:** struktur swing M15 terkonfirmasi WAJIB searah dengan konsensus H1+H4: BUY = M15+H1+H4 semuanya bullish (HH+HL); SELL = ketiganya bearish (LH+LL). M15 netral/berlawanan = entry diblokir (status WAIT; label dashboard "WAIT / M15-H1-H4 STRUCTURE NOT ALIGNED").
- **Tidak berubah:** layer 1 (ekstrem ≥1000 point dari open M15, gate warna candle pullback, pelemahan 1–4 tick ATAU sentuhan-wick ≤0,5 tick), layer 2+ (ekstrem baru lebih baik), cap 5 layer, seluruh manajemen posisi #204 (TREND_HOLD dari fill, TP1/TP2, close defensif opsi C, SL broker, HARD LOSS GUARD).
- Log entry & status kini juga menampilkan nilai struktur M15 (audit).
- Catatan infrastruktur: sandbox di-reprovision antar-giliran sehingga histori git lokal sempat reset ke base; dipulihkan dengan `git reset --soft` ke branch remote (tidak ada pekerjaan hilang; remote RAYYAN & arena utuh).
- Build **#205**.

## 9. Penghapusan Aturan 1000 Point #206

Owner directive 2026-12-04: minimal jarak Open→extreme 1000 point
dihapus total. Layer 1 sekarang kualifikasi dengan extreme live M15 apa
pun (membuat low/high baru dibanding open) + konfirmasi weakening /
wick-touch — tanpa syarat jarak dari open.

- Input `PowerfullMinExtremeDistancePoints` (1000) dihapus; turunannya
  `minExtremePoints`, `minExtremeDistance`, `buyExtremeDistanceReached`,
  `sellExtremeDistanceReached` dihapus semua.
- Jalur trail (normal) & jalur wick ≤0.5-tick: syarat jarak open→extreme
  untuk layer 1 dihapus; layer 2+ TETAP wajib harga lebih baik (memperbaik
  extreme).
- Semua gerbang lain TIDAK berubah: gate struktur M15+H1+H4 (#205), warna
  candle live, weakening/wick-touch, duplicate guard, cap 5 layer, mirror
  buy/sell, dan manajemen posisi #204.
- Konsekuensi: entry jauh lebih sering (candle baru 100 poin pun sudah
  lolos syarat jarak) — filter utamanya kini struktur 3-TF + warna candle
  + konfirmasi reversal, bukan jarak.

## 10. Konversi SL ke Nilai Uang & Penghapusan PIP #207

Owner directive 2026-12-04: "semua nilai PIP diratakan menjadi konversi ke
nilai uang" — dikonfirmasi YA berlaku per posisi, dan `StandalonePipSize`
diminta hapus total.

- Input `PowerfullStopLossPips` (PIP) **diganti** `PowerfullStopLossMoney`
  (USD/nilai akun per posisi). Isi 0 = entry tetap diblokir (`BLOCKED_SL_MONEY`).
- Konversi otomatis: jarak harga = money / ((tickValue/tickSize) × lot),
  dibulatkan ke tick broker (floor, risiko aktual ≤ nilai yang diminta),
  divalidasi terhadap broker minimum stop. Fungsi baru
  `powerBuildMoneyStopLoss` menggantikan `powerBuildPipStopLoss`.
- Konsekuensi lot: lot naik → jarak SL harga mengecil, risiko per posisi
  tetap terkunci di nilai dollar. 5 layer terbuka = 5 × nilai SL.
- Input `StandalonePipSize` **dihapus total**. PIP internal untuk geometri
  legacy/gateway kini diturunkan sebagai 10 × point (konvensi XAUUSDm,
  sama dengan nilai input lama 0.10). `powerCfg[0].stopPips` = 0 (jalur
  PIP legacy mati; broker SL selalu dipasang saat entry).
- Laporan CSV: kolom `sl_pips_setting` → `sl_money_setting`.
- Status/log: `BLOCKED_SL_PIPS` → `BLOCKED_SL_MONEY`, log entry
  `SL_PIPS=` → `SL_MONEY=`.
- Jalur gateway (buyLimitEnabled/stopPips dari server) tidak tersentuh;
  di standalone jalur itu memang mati.
- Semua aturan entry TIDAK berubah: gate struktur M15+H1+H4 (#205),
  tanpa minimum jarak (#206), warna candle, weakening/wick-touch,
  duplicate guard, cap 5 layer, mirror buy/sell, manajemen posisi #204.

## 11. Redesign Tampilan Chart #208

Owner directive 2026-12-05 (gaya mengikuti mockup kandidat kanan):

- **Background chart putih** (`CHART_COLOR_BACKGROUND` putih, foreground +
  grid terang); candlestick tetap hijau/merah.
- **Panel kontrol tema light/modern**: kartu putih, edge abu tipis, teks
  slate gelap; status pill, box profit/loss, floating P/L memakai tint terang.
- **Market struktur dilebur ke panel kontrol, 4 baris**: M15 (struktur +
  warna candle live), H1, H4, ENTRY STATE. Kartu terpisah di kanan
  (STRUCTUREFOOTER) dihapus.
- **RUNNING LAYERS / 5 SLOT (BARU)**: 5 baris L1–L5 menampilkan side,
  harga entry, dan SL tiap layer aktif; slot kosong tampil "-".
- **Tag harga sumbu kanan ditambah**: SL per posisi (crimson) dan
  M15 LOW / M15 HIGH (cyan, ekstrem live M15). Tag ENTRY/TP1/TP2/S-R
  tetap seperti sebelumnya.
- **Riwayat entry close dihapus dari chart**: fungsi
  `powerDrawClosedTradeBox` dihapus total, pemanggilnya dihapus, dan objek
  `RAYYAN_CLOSE_*` yang tertinggal dibersihkan saat init. Laporan
  CSV/HTML TIDAK berubah (audit win/los tetap di file).
- Logika entry, manajemen posisi, dan semua gerbang TIDAK berubah;
  slice entry terverifikasi identik byte-per-byte dengan #207.

## 12. Penyelarasan Mockup #209

Owner directive 2026-12-05: panel kontrol + garis warna harus mengikuti
mockup yang disetujui ("referensi saran gambar").

- **Garis full-width untuk SEMUA tag sumbu kanan**: fungsi baru
  `powerDrawTagLine` (OBJ_HLINE solid width 1, warna tag) dipanggil untuk
  ENTRY (lime/tomato), SL (crimson), M15 LOW/HIGH (cyan). S/R dan TP1/TP2
  memang sudah punya garis sejak sebelumnya. Nama garis berprefix
  `RAYYAN_RIGHT_PRICE_*_LINE` dan masuk keepNames agar cleanup tetap aman.
- **Panel mockup-style**: kartu berbingkai `STRUCTCARD` dan `RUNCARD`
  membungkus blok MARKET STRUCTURE (4 baris) dan RUNNING LAYERS (5 slot);
  tiap baris diberi titik warna (●) di kiri teks gelap; baris layer aktif
  memakai panah ↑ BUY / ↓ SELL.
- Logika entry/manajemen/tidak berubah; slice entry identik dengan #207.

## 13. Penghapusan Market Structure dari Panel #210

Owner directive 2026-12-05: "hilangkan saja market struktur pada panel
kontrol".

- Blok MARKET STRUCTURE (kartu STRUCTCARD, header, 4 baris + titik warna,
  berikut rantai komputasi entry-state di dashboard) dihapus dari
  `powerDashboardRefresh`. Status entry tetap tersedia di log Experts dan
  status yang dipublikasikan EA; hanya barisnya yang hilang dari panel.
- Kartu RUNNING LAYERS naik ke y=528 (header 535, baris 549..601) dan tinggi
  panel BG dipangkas 690 → 604 agar tidak ada ruang kosong.
- Garis tag full-width (#209) tidak berubah. Logika entry/manajemen tidak
  tersentuh; slice entry identik dengan #207.

## 14. Penghapusan Kotak Nilai Support/Resistance #211

Owner directive 2026-12-05 (screenshot): "support dan resisten ada kotak
nilai di hapus saja".

- Kotak nilai S/R di tepi kanan chart (`RAYYAN_DYNAMIC_SR_*_RIGHT_BOX/_TEXT`)
  tidak lagi digambar. Garis S/R (M15/H1/H4, SUPPORT biru / RESISTANCE merah)
  tetap seperti semula — hanya kotak tulisan di kanan yang hilang.
- Refresh chart menghapus kotak lama secara paksa di setiap siklus, jadi chart
  yang sudah menempel EA akan membersihkan kotaknya sendiri setelah update.
- Kotak M15 LOW/HIGH, ENTRY dan SL tidak disentuh (owner hanya menyebut S/R).
- Logika entry tidak tersentuh.

## 15. Panel Kontrol Gaya Mockup #212

Owner directive 2026-12-05 (lampiran mockup + konfirmasi): panel kontrol
diganti ke tampilan mockup — kartu putih, tipografi besar, badge LIVE — dengan
tambahan Winrate/Win/Loss dan Total Profit/Total Loss.

- Judul besar "RAYYAN / POWERFULL" + badge LIVE/OFF (mengikuti status Algo
  Trading); baris kedua: simbol · harga bid live · spread aktual broker.
- MARKET STRUCTURE ringkas 3 baris (M15/H1/H4: Bullish/Bearish/Neutral, titik
  warna mengikuti arah struktur swing terkonfirmasi). Versi detail 4 baris
  (impuls/konsolidasi/entry state) tidak dikembalikan; hanya ringkas seperti
  permintaan owner.
- RUNNING LAYERS: 5 baris slate gelap "L# → Entry … | SL …" (slot kosong bar
  abu terang). L1 = posisi paling lama terbuka (urutan layer EA).
- Session Stats: Range • High • Low (jendela sesi bila aktif, selain itu hari
  broker berjalan; cache 30 detik, sumber data M15 live).
- Floating P/L besar + persentase terhadap saldo akun (profit floating memakai
  field Profit MT5 yang sama dengan tab Trade).
- TAMBAHAN sesuai permintaan owner: WINRATE / WIN / LOSS dan TOTAL PROFIT /
  TOTAL LOSS (statistik sesi, panel di atas divider).
- Dibuang dari panel lama (bukan bagian dari mockup): kartu candle M15/H1/H4,
  kotak TOTAL ENTRY / CLOSED TRADES, kotak PEAK, harga besar terpisah.
- Garis & tag di chart tidak berubah dari #211. Logika entry tidak tersentuh;
  slice entry identik dengan #211; brace 523/523.

## 16. Rebuild S/R + Panel v3 #213

Owner directive 2026-12-05 (double complaint): panel terlapis & M15/H1/H4
harus SEJAJAR; panel diberi kotak per bagian; S/R tidak tampil berwarna
meski 3 kali revisi.

Akar masalah "terlapis": build #212 meng-create-if-missing label/kotak baru
tapi lupa ObjectDelete objek lama (QUOTE/SPREAD/STATUSBOX/STATUS/SYMBOL dari
build #208-211) yang masih menempel di chart — harga tampil 2x di atas dan
badge LIVE menimpa judul. #213 menambah purge nama-nama tersebut (sekali per
refresh) + simbol lama dihapus.

Panel v3: struktur M15/H1/H4 SEJAJAR 3 kartu (label TF kecil + teks
Bullish/Bearish/Neutral berwarna arah); setiap bagian diberi kartu tipis
(MARKET STRUCTURE / RUNNING LAYERS / WINRATE+WIN+LOSS / TOTAL PROFIT+LOSS);
tinggi BG 502→510; badge LIVE digeser (x=238) dan judul 14pt agar tidak
tumpang tindih; baris harga tunggal (simbol · bid · spread aktual).

S/R total rebuild: level = extreme tertinggi-terendah N bar terakhir
(M15 96, H1 120, H4 60 bar; scan start=1 sehingga bar yang masih
berjalan dilewati dan hanya bar utuh yang dipakai),
sehingga garis SELALU berada di dalam range harga yang tampil (fractal 100
bar sebelumnya bisa jauh di luar range → "garis tidak muncul"). Objek lama
(RAYYAN_DYNAMIC_SR_*, RAYYAN8_SR_*, RAYYAN_SR2_*) dipurge sekali di refresh
dan di OnDeinit; garis baru width 2 solid, SUPPORT biru-600 C'37,99,235' /
RESISTANCE oranye-600 C'234,88,12', label kecil ON-LINE putih-di-atas-warna
("M15 SUPPORT 1752.30"), anchored ke tepi kiri area visible. Kotak nilai di
tepi kanan chart TIDAK dikembalikan (owner directive #211). Garis S/R
menjadi referensi tampilan saja; level TP2 confirmation tetap memakai
powerLatestSwingLevels yang tidak diubah.

Logika entry tidak tersentuh; slice entry identik; brace 523/523.

## 17. Fix Kompilasi Label S/R #214

Build #213 gagal di job "Compile MQL5 EAs" (log artifact tidak dapat diunduh
- blob storage di luar proxy; diinvestigasi dari diff). Tersangka utama:
label teks S/R memakai properti OBJPROP_BACKGROUND/OBJPROP_BGCOLOR yang
bukan properti OBJ_TEXT valid. Fix #214: label S/R memakai set properti yang
SAMA seperti TP label yang sudah terbukti kompilasi (OBJPROP_COLOR +
OBJPROP_BACK), tanpa BGCOLOR; arithmetic datetime disederhanakan
(datetime + int seconds). Isi S/R (rebuild recent extremes) tidak berubah.

PELAJARAN: jangan memakai properti objek MQL5 yang belum dipakai di kode ini;
selalu cermin pola objek serupa yang sudah terbukti kompilasi (TP labels).

## 18. Panel Mockup B #215 (owner directive)

Owner: tampilan ikut mockup (tanpa tag S/R tepi kanan), harga realtime dipindah
di BAWAH badge LIVE dan diperbesar, teks kecil dibuat bold, kartu per bagian
dibuat lebih tegas (kesan 3D).

- Harga realtime 17pt bold (halograf kanan panel) tepat di bawah badge LIVE;
  simbol + spread di kiri baris yang sama; semua teks kecil dinaikkan ke 8pt
  Arial Bold dan warna mute lebih gelap (C'71,85,105'); judul bagian
  (MARKET STRUCTURE / RUNNING LAYERS) diberi emboss (duplikasi label +1,+1
  putih lalu teks gelap di atas).
- Kartu bagian dibuat terangkat: fill C'245,248,251', tepi tegas
  C'170,183,205', garis highlight putih di tepi atas + bayangan C'198,208,222'
  di tepi bawah; tinggi panel 502→530.
- S/R tetap garis + label ON-LINE (#214); TIDAK ada kotak/tag nilai S/R di
  tepi kanan (owner pilih B); garis entry/SL/TP & tag posisi tidak berubah.
- Logika entry tidak tersentuh; slice identik; brace 526/526.

## 19. Chart Hitam + S/R Bersih Total + Panel Hitam #216

Owner directive 2026-12-05 (screenshot BTCUSDm H1): kembalikan chart MT5
hitam seperti semula; garis S/R masih menampilkan kotak nilai dan berkedip
(error) — hapus dulu lalu buat ulang bersih; panel kontrol dibuat mockup
hitam.

Root cause "berkedip": label ON-LINE S/R (SR2_*_TXT) diikat ke tepi kiri
area visible sehingga berpindah-pindah setiap chart bergeser = mata melihat
kedip; selain itu M15 LOW/HIGH right-edge boxes masih tersisa. Fix:
- S/R kini HANYA garis (M15 96 / H1 120 / H4 60 bar utuh, extreme
  tertinggi/terendah) — tidak ada label ON-LINE, tidak ada kotak nilai,
  tidak ada objek lain selain HLINE. Warna untuk background hitam:
  SUPPORT biru C'59,130,246', RESISTANCE oranye C'251,146,60', width 2.
- Purge legacy tetap bekerja: RAYYAN_DYNAMIC_SR_*, RAYYAN_SR2_* (termasuk
  *_TXT), RAYYAN8_SR_* dihapus sekali saat EA attach + di OnDeinit.
- M15 LOW/HIGH: kotak nilai dihapus (RAYYAN_RIGHT_PRICE_M15_LOW/HIGH_BOX/
  _TEXT tidak terdaftar lagi di keepNames sehingga trailing sweep menghapus
  objek lama); garis cyan full-width C'34,211,238' tetap.
- Chart: background C'0,0,0' (klasik MT5), grid C'38,38,38', foreground
  C'150,150,150', candle bull C'0,214,96' / bear C'244,70,70'.
- Panel: mockup hitam — BG C'16,18,23', teks off-white C'236,239,244',
  mute C'158,168,184', kartu bagian lebih terang C'24,27,34' dengan tepi
  tegas C'58,64,78' (highlight atas C'52,57,70' / bayangan bawah hitam),
  baris layer fill C'40,52,75', badge LIVE hijau-tint gelap / OFF amber
  gelap, emboss judul bagian pakai bayangan hitam.
- Kotak nilai milik POSISI (ENTRY/SL) dan TP1/TP2 tidak berubah — hanya
  elemen non-posisi yang dibersihkan.
- Logika entry tidak tersentuh; slice identik; brace 526/526.

## 20. Kartu Kosong WINRATE/PROFIT + S/R di Lapisan Bawah + Panel Hitam Nyaman #217

Owner directive 2026-12-05 (screenshot BTCUSDm H1, panel nyaris tak terlihat):

Root cause kartu WINRATE/WIN/LOSS & TOTAL PROFIT/LOSS kosong total: label teks
dibuat dengan zorder 10050 tetapi SELURUH rectangle-label dashboard diberi
zorder INT_MAX (BG INT_MAX-16, kartu INT_MAX) sehingga kotak digambar DI ATAS
teks; untuk objek tertentu (mis. bar layer) MT5 tidak meng-cover sehingga
kebetulan terlihat — inkonsistensi inilah penyebab teks "menghilang".
Fix: tumpukan layer eksplisit — BG zorder 10000, semua kotak/kartu 10040,
strip aksen 10045, semua label 10050.

Slot lain:
- S/R garis dipindahkan ke depan (OBJPROP_BACK=false, ZORDER 5000) dan warna
  background putih (blue-600/orange-600) sehingga "tampilkan ke atas agar
  terlihat" di sisi kanan = TERPENUHI; garis M15 extreme jadi cyan gelap
  C'8,145,178'.
- Chart dikembalikan ke skema default MT5 (background putih, candle
  hijau/merah) sesuai permintaan "background mt5 default".
- Panel hitam lebih enak dipandang: BG C'30,34,44' (bukan hitam pekat),
  teks off-white, dan SETIAP kartu bagian punya warna aksen sendiri —
  STRUCTURE biru C'96,165,250', RUNNING LAYERS teal C'45,212,191',
  WINRATE/WIN/LOSS hijau C'74,222,128', TOTAL PROFIT/LOSS amber
  C'251,191,36' — header bagian memakai warna aksen masing-masing + strip
  aksen 3px di tepi kiri kartu. Sel empty bars & teksnya dipercerah agar
  terbaca.
- Session Stats tidak lagi menempel (nilai digeser x=98).
- Slice entry identik; brace 526/526.

## 21. Stat Bar Layers-Style #218

Owner 2026-12-06: nilai di panel tetap tidak terlihat/terlapis; minta semua
fitur berada di dalam kotak dan sesuai mockup.

Kartu WINRATE & TOTAL PROFIT (SECTC/SECTD) TERBUKTI tidak menampilkan teks
di chart owner di dua build berturut-turut. Diganti dengan bar statis penuh
lebar (STRATBAR / STRATBAR2) memakai pola IDENTIK dengan RUNNING LAYERS yang
selalu tampil: bar gelap + teks berwarna aksen di atasnya. TOTAL PROFIT dan
TOTAL LOSS kini 2 baris di dalam satu bar; Session Stats & Floating P/L
digeser naik; tinggi panel 480. Objek SECTC/SECTD* lama dipurge agar tidak
tersisa di chart. Slice entry identik; brace 526/526.

## 22. Rombak Panel Total + Mockup Sederhana #219

Owner 2026-12-06: "panel kontrol masih terlapis. rombak keseluruhan. buat mockup
sederhana" — fitur harus di dalam kotak.

AKAR MASALAH sesungguhnya (bukan zorder): objek chart MT5 TIDAK HILANG saat EA
dilepas, jadi kartu/box dari build lama tetap menumpuk di chart selamanya.
Daftar legacy-names tidak pernah lengkap → ghost card hijau/merah (build 2xx)
terus menutup teks.

Perbaikan total:
1. WIPEX: sekali per attach, ObjectsDeleteAll(0,"RAYYAN_DASH_") — SEMUA objek
   dashboard dihapus lalu digambar ulang bersih (static dashWiped).
2. Panel DIGANTI GRID FLAT sederhana (panel_mockup_v3_sederhana.png): header
   (judul + LIVE + simbol + harga + spread), BOX A MARKET STRUCTURE (3 sel),
   BOX B RUNNING LAYERS (5 bar), BOX C WINRATE/WIN/LOSS, BOX D TOTAL
   PROFIT/LOSS, BOX E SESSION STATS + FLOATING P/L. Tidak ada lagi kartu 3D,
   accent-stripe composite, atau label-shadow.
3. Path baru dipakai untuk teks panah: ASCII "->" (bukan unicode) demi font MT5.
4. Mockup: panel_mockup_v3_sederhana.png (dibuat programatik, datar, flat).

CATATAN: screenshot owner menampilkan desain kartu hijau/merah LAMA (pre-217)
→ chart tsb hampir pasti menjalankan .ex5 BASI (bukan build terbaru) atau EA
lain. Wajib verifikasi file yang diattach = build terbaru dari artifact.

Slice entry IDENTIK; braces 520/520.

## 23. Rombak Total dari Akar + Rebuild RY2 #220

Owner 2026-12-06: "bangun ulang, hapus semua file panel kontrol dan support
dan resisten, sampai ke akar" (form konfirmasi dilewati — dikerjakan dengan
judgment konservatif: TIDAK menyentuh file EA lain yang direferensikan CI;
rombakan total terjadi di dalam EA utama).

DIHAPUS (RayyanM15_entry.mq5):
- Seluruh panel lama: powerDashboard{Label,Box,Delete,Stats,DirectionText,
  CachedSwingStructure,SessionRange,FormatMoney,LabelRight,Refresh} + globals
  stats cache + override invalidation (OnTick deal handler & 3 situs lain).
- Seluruh S/R lama: RAYYAN8_SR_* (updateSR/drawLevel/onSR/SRLookbackBars),
  RAYYAN_SR2_* + powerRecentExtremeLevels, M15 extreme tags
  (RAYYAN_RIGHT_PRICE_M15_*_LINE).
- applyAll() kini hanya ChartRedraw; RAYYAN_DYNAMIC_SR_ purge dihapus dari
  refresh-path, dipindah ke wipe on-demand + OnDeinit wipe menyeluruh.

DIBANGUN ULANG dari nol (nama objek baru, tidak mewarisi objek lama):
- Panel flat grid RY2_P_* (BOX A..E + header + LIVE) — spesifikasi = mockup
  panel_mockup_v3_sederhana.png; wipe sekali per attach (RAYYAN_DASH_ + RY2_P_).
- S/R RY2_SR_{M15,H1,H4}_{S,R} OBJ_HLINE saja (lines only) + M15 guide lines
  RY2_M15_HI/LO; legacy wipe sekali per attach; OnDeinit menghapus SEMUA objek
  panel/S/R (RAYYAN_DASH_, RY2_*, RAYYAN8_SR_*, RAYYAN_SR2_*, dst).
- Tidak ada kotak nilai S/R di tepi kanan (sebelumnya sudah dihapus #211/#216).

CATATAN JUJUR: screenshot owner 2026-12-06 menampilkan desain LAMA (kartu
hijau/merah, panel navy, lebar ~150px) → chart tsb menjalankan .ex5 BASI atau
EA RAYYAN lain; build #217–#219 tidak pernah memakai desain itu. File EA lain
di repo (RayyanD1Standalone*, Rayyan4GatewayEA) DIPERTAHANKAN karena dirujuk
workflow CI artifact.

Slice entry IDENTIK (byte compare vs /tmp/ea_pre220.mq5); braces 512/512.

## 24. Chart Warna = Bawaan MT5 #221

Owner 2026-12-06: "kembalikan background chart mt5 ke default. sebelumnya
berwarna hitam. pastikan warna background bawaan mt5."

Sejak #208 EA MEMAKSA warna chart (putih #208, hitam #216, putih #217).
#221: SEMUA override warna dihapus (background/grid/candle/foreground).
EA menerapkan template bawaan MT5 "Green on Black.tpl" (background hitam)
saat init — file bawaan terminal; jika tidak ada, warna = default terminal.
EA tidak lagi melukis chart; template/warna yang dipilih user tidak dilawan.
Slice entry IDENTIK; braces 512/512. CHART_FOREGROUND=false dipertahankan
(bukan warna; menjaga garis BACK=true tetap tampak di belakang candle... —
objek S/R RY2_SR_ tetap BACK=false/zorder 5000 di foreground).

## 25. Revisi chart overlay (BELUM DI-BUILD) — 2026-12-06

Perintah owner: tampilkan di MT5 garis ENTRY + TP1 + TP2 untuk SETIAP layer
yang open; buat S/R dinamis M15 dan H1; JANGAN build sampai ada perintah;
revisi ini masuk ke build terakhir berikutnya.

REVISI 1 (per layer open):
- Hitung nomor layer (posisi terbuka paling lama = L1) di powerUpdateTrailingTPChart.
- Tag kanan ENTRY: "L1 BUY 5.00 +$239.60" (layer+side+lot+P/L, tanpa ticket).
- Tag kanan SL/TP1/TP2: "SL L1 #ticket @harga" / "TP1 L1 @harga" / "TP2 L1 @harga FZN".
- Garis ENTRY/SL/TP1/TP2: width 2, BACK=false, ZORDER 5000 (foreground).
- TP1/TP2: OBJ_TEXT "TP1 35% RETRACEMENT" DIHAPUS; tag kanan jadi box (sama
  seperti ENTRY/SL). powerRightChartPriceLabel() DIHAPUS.

REVISI 2 (S/R dinamis M15 & H1):
- rySwingLevels(): swing high/low terkonfirmasi (fractal 2-2), jendela rolling
  (M15 48 bar ≈12 jam, H1 72 bar ≈3 hari), cache per-bar; fallback ke extreme
  rolling bila fractal tidak ada.
- M15: garis solid 2px; H1: garis DASH 2px; warna support biru / resistance
  oranye; lines only (tanpa kotak nilai di kanan — aturan lama dihormati).
- H4 tetap extreme rolling 60 bar (tidak diubah).

STATUS: working tree saja, BELUM commit/push/build. Menunggu perintah owner.
Slice entry IDENTIK; braces 522/522.

## 26. Panel Pro Light (bitmap) #222 — 2026-12-06

Perintah owner: lanjutkan proses build EA; terapkan SEMUA perubahan pending
(revisi §25 + panel Pro Light yang diminta sebelumnya: mockup "Pro Light —
terang & neon glass", opsi 2; RUNNING LAYERS di bagian bawah panel).

IMPLEMENTASI (menggantikan grid flat RY2_P_*):
- 14 aset PNG pre-render disimpan di mt5/Resources/prolight/ (panel_bg, header,
  pill_live/pill_off, card_structure/winrate/profit/session/layers, cell_m15/h1/h4,
  row_fill, row_empty) — teks statis (judul card, TOTAL PROFIT/LOSS, FLOATING P/L,
  nama TF, label card) di-BAKE ke bitmap; glow/shadow/radius/glass mustahil native
  di MT5, jadi semuanya ter-render di asset.
- Panel digambar via #resource + OBJ_BITMAP_LABEL (ry2Bitmap, ZORDER 10040);
  teks dinamis (symbol, harga besar navy, spread, nilai struktur M15/H1/H4,
  winrate+WIN/LOSS, total profit/loss, range+high+low sesi, floating P/L, baris
  L1..L5) via OBJ_LABEL/OBJ_LABEL-right (ry2Label/ry2LabelRight, ZORDER 10050,
  Arial Black / Arial Bold); posisi di-anchor ke koordinat asset.
- Bottom = RUNNING LAYERS (wajib): L1..L5; layer aktif = pill cyan (row_fill)
  + teks Entry/SL; layer kosong = ghost (row_empty, abu).
- Wipe sekali per attach & deinit: RY2_P_, RY2B_* (OBJ_BITMAP_LABEL/OBJ_LABEL).
- slice entry TIDAK berubah; braces 520/520.
- CATATAN BUILD: CI (rayyan-build.yml) HANYA menyalin .mq5 ke Experts\; step
  compile diubah agar ikut menyalin mt5/Resources/prolight\*.png ke
  Experts\prolight\*.png (path #resource: MQL5 resolve relatif ke ROOT MQL5
  terminal, bukan file sumber — assets disalin ke MQL5\prolight dan
  direpresentasikan sebagai Images\\prolight\\*.png. Perubahan path resources
  WAJIB ikut di build berikutnya.

Slice entry IDENTIK (byte compare vs /tmp/ea_pre222.mq5); braces 520/520.

## 27. Fix panel (anchor) + candle custom #223 — 2026-12-06

Owner: panel kontrol TIDAK ADA BACKGROUND (perbaiki); berikan custom warna candle
merah dan hijau.

FIX PANEL (akar masalah): ry2Bitmap/ry2Label tidak meng-set OBJPROP_ANCHOR —
default anchor MT5 bukan LEFT_UPPER, sehingga seluruh bitmap (termasuk
panel_bg 316px + semua card) ter-shift ke kiri & clipped keluar layar;
teks (RY2B_T_*) ikut ter-shift. FIX: OBJPROP_ANCHOR=ANCHOR_LEFT_UPPER pada
ry2Bitmap dan ry2Label. Label kanan tidak berubah (dihitung dari ekor).

CANDLE CUSTOM (permintaan owner, mengesampingkan #221 khusus untuk candle):
CHART_COLOR_CANDLE_BULL=C'38,166,91' (hijau #26A65B), CHART_COLOR_CANDLE_BEAR
=C'240,81,93' (merah #F0515D), TradingView-style; diterapkan di init setelah
template "Green on Black". Template, candle mode, dan warna lain tidak diubah
EA; warna candle kembali ke template saat chart re-attach.

Build di-bump 222 -> 223. Slice entry IDENTIK (byte compare vs HEAD=#222).
Braces 520/520.

## 28. Panel: resource path backslash + candle standard #224 — 2026-12-06

Owner (screenshot): panel belum juga bagus; sepertinya tidak ditempatkan pada
lapisan paling atas; perbaiki dengan detail. Warna hijau/merah candle terlalu
mencolok — berikan warna STANDAR seperti MT5 Android.

AKAR MASALAH GAMBAR (bukan candle): dokumentasi resmi MQL5 —
"Forward single slashes are not supported" di #resource; separator WAJIB double
backslash. Compiler menerima path forward-slash (file tetap kebaca) tapi nama
resource saat runtime tidak cocok sehingga OBJ_BITMAP_LABEL tidak pernah
me-render — di chart tampak kotak-kotak outline merah kecil (bitmap gagal
muat) menumpuk di area panel; teks tetap tampil karena bukan gambar. FIX:
#resource "prolight\\...\\*.png" dan "::prolight\\...\\*.png" (double
backslash, relative ke file sumber; CI menyalin 14 PNG ke Experts\prolight di
data profile — sudah benar).

CANDLE: custom hex TradingView (bull #26A65B bear #F0515D) DIHAPUS — terlalu
mencolok menurut owner. EA tidak lagi menyentuh CHART_COLOR_CANDLE_*; candle
mengikuti warna STANDAR template MT5 'Green on Black' (tampilan mirip MT5
Android). Template, candle mode, serta CHART_FOREGROUND=false TIDAK diubah.

Z-ORDER (lapisan paling atas): seluruh objek panel RY2B_* permanen di layer
teratas — BACK=false, OBJPROP_ANCHOR=ANCHOR_LEFT_UPPER (sejak #223), ZORDER
10040 (bitmap) / 10050 (label), di atas objek S/R (5000) maupun grid chart.
Jika setelah #224 masih terlihat tertindih, kirim screenshot baru.

Build di-bump 223 -> 224. Slice entry IDENTIK (byte compare vs HEAD).
Braces 520/520.

## 29. Winrate overlap nudge #225 — 2026-12-06

Dari pratinjau #224: angka winrate 16px (y=153) menabrak judul kartu WINRATE
(baked asset, ~y=151). Koord Y digeser: angka 153->159, WIN/LOSS 162->166.
Tidak ada perubahan lain; slice entry IDENTIK; braces 520/520.

## 30. Bitmap BMP + diagnostik #226 — 2026-12-06

Owner (screenshot MT5 H1): panel MASIH tanpa background — teks dark navy tidak
   terbaca di chart hitam (sheet putih tidak render), kotak outline merah
   = placeholder OBJ_BITMAP_LABEL gagal bind resource.

ROOT CAUSE #2: dokumentasi MQL5 — resource sederhana dijamin untuk BMP/WAV;
   PNG tidak dijamin (docs menyebut &quot;unknown resource type&quot; untuk tipe
   selain BMP/WAV; build baru sering menerimanya, build terminal MT5 user ini
   tidak me-render PNG → semua 14 bitmap gagal). Selain itu compile 224/225
   &quot;0 errors 0 warnings&quot; tapi runtime tetap gagal — kesalahan tidak
   tertangkap CI karena CI hanya compile, tidak menjalankan chart. FIX:
   - 14 aset dikonversi PNG -> 32bpp BMP (BGRA, bottom-up BI_RGB), embed via
     #resource "prolight\\*.bmp" + OBJPROP_BMPFILE "::prolight\\*.bmp".
   - ry2Bitmap menambahkan diagnostik: Print gagal create/bind + GetLastError.
   - CI menyalin *.bmp (bukan *.png) ke Experts\prolight di data profile.
   - Catatan owner: teks navy pada sheet putih yang tidak render tampak hilang
     semua di chart hitam — normal, akan terbaca setelah bitmap tampil.
Jika setelah #226 masih gagal, buka tab Experts di terminal: cari
   "RAYYAN PANEL:" — error code menyatakan persis apa yang gagal.

Build di-bump 225 -> 226. Slice entry IDENTIK (byte compare vs HEAD).
Braces 520/520.

## 32. Build 227 dihapus + build 228 (perbaikan panel #226) — 2026-12-06

Permintaan owner (Bahasa Indonesia, lugas):
- "hapus build #227 dari github" -> artifact 15981908873 DIHAPUS; workflow run
  47637794393 DIHAPUS; kode native panel di-revert via PR #47 (RAYYAN kembali
  ke keadaan bitmap #226 = commit revert 1fdee4b).
- "kita lanjutkan perbaikan #226" -> perbaikan berikut DI ATAS bitmap #226:

1. Garis S/R, Entry, TP1, TP2, SL (z=5000) TIDAK LAGI menutupi panel:
   z-order OBJ_BITMAP_LABEL panel 10040 -> 2147483400,
   OBJ_LABEL teks panel 10050 -> 2147483600 (di bawah tag tepi kanan 2147483647).
2. Semua teks panel (termasuk ukuran kecil 6-9pt) memakai font "Arial Black".
3. Setiap kotak dibuat FLAT + tegas per kolom (assets di-REGENERATE 32bpp BMP
   + alpha, DejaVuSans-Bold): panel BG border slate 2px; kartu putih border
   #8B99AB 2px radius 10px; judul baked tegas (MARKET STRUCTURE / WIN RATE /
   PROFIT-LOSS / SESSION STATS / RUNNING LAYERS); sel TF tegas fill
   #ECEFF4 border slate; baris layer row_fill #D7F6FD border #0891B2 /
   row_empty putih border #C7CFD9; pill LIVE hijau tegas / OFF amber.
   Sudut rounded-rect di luar alpha=0 (tanpa kotak hitam).
4. Posisi value amber TOTAL PROFIT (y 213->202) & TOTAL LOSS (y 233->224)
   diselaraskan dengan label baked (rel 32/54).

Build di-bump 226 -> 228 (227 tidak dipakai karena dihapus). Slice entry
IDENTIK (byte compare vs HEAD). Braces 521/521.

## 33. Build 229 — akar masalah panel #228 (lines tembus + layout berantakan) — 2026-12-06

Root cause #3 (dari screenshot owner di MT5, BTCUSDDm H1):
- OBJPROP_ZORDER MT5 BUKAN properti visual layering — hanya prioritas event klik
  mouse (lihat docs mql5 OBJPROP_ZORDER + forum 500114). Secara VISUAL objek
  digambar sesuai URUTAN PEMBUATAN. Itu sebabnya garis chart (S/R, TP1/TP2
  dinamis, Entry/SL) yang dibuat SETELAH panel selalu menutupi panel —
  berapapun z-order yang dipasang.
- FIX: semua garis chart EA (S/R dinamis M15/H1/H4, Entry, SL, TP1/TP2 dinamis)
  sekarang dibuat dengan OBJPROP_BACK=true -> selalu di LATAR (di belakang
  candle & panel), deterministik di mana pun urutan pembuatannya.
- Tag harga tepi kanan (powerDrawTagLine box/text) TETAP front (di luar area panel).

Layout dibangun ulang (grid pasti, semua teks OBJ_LABEL + font Arial Black):
- Panel BG 316x644: strip navy brand baked (RAYYAN / POWERFULL) + divider.
- Kartu (plain, assets baru): x=10 w=296; MARKET y124 h92 (sel 86x32 x3,
  label TF kecil + status 9pt bold) / WIN RATE y222 h66 /
  PROFIT-LOSS y294 h92 (separator 1px baked, label TOTAL PROFIT/LOSS kecil
  abu + value amber 12pt kanan) / SESSION y392 h84 / RUNNING LAYERS y482 h152.
- Row layer 272x20, teks 7pt ASCII saja ("->" dan "•" dihapus; hanya "|").
- Price 19pt; SPREAD kanan; semua judul section 8pt Arial Black slate.
- header.bmp (navy bar terpisah) DIHAPUS - digantikan strip baked di panel_bg.
- ESRV 6pt (muat "Range x | High y | Low z").

Build bump 228 -> 229. Slice entry IDENTIK (byte compare vs HEAD).
Braces 522/522.

## 34. Kroscek #229 + Build 230 — 2026-12-06

Kroscek hasil #229 (audit numerik layout, PIL AABB vs asset/kartu):
- DEFECT #1 (nyata): ry2LabelRight estW faktor 0.60 terlalu kecil untuk Arial
  Black (lebar aktual ~0.95 em/karakter) -> teks rata-kanan bisa melebar keluar
  kartu/BG di sebelah kanan (SPREAD/WIN/LOSS/DPV/DNV/LSUB).
  FIX: faktor estW 0.60 -> 0.95 (anchor kiri terhitung ulang, teks selalu
  berakhir <= xRight).
- DEFECT #2 (minor): anchor teks rata-kanan panel persis di 306 = menempel
  border kartu. FIX: anchor 306 -> 298 (padding 8px).
- T_CWIN/CLOSS/DPV/DNV/LSUB "keluar kartu" pada audit toleransi 4px kini
  berakhir di x<=301 (di dalam kartu, tepi BG 320).
- Tumpang tindih antar label: tidak ada (audit AABB per kartu).
- Verifikasi teknis: slice entry IDENTIK vs origin/RAYYAN; braces 522/522.

Build bump 229 -> 230.

## 35. Build 231 — panel kontrol DIHAPUS + background chart hitam (default MT5) — 2026-12-06

Permintaan owner:
"hapus panel kontrol dan background chart mt5 kembalikan ke tampilan default
mt5 yang bewarna hitam."

- Panel kontrol dihapus total dari EA: resources prolight (13 BMP) + aset
  folder dihapus; fungsi ry2Bitmap/ry2Label/ry2LabelRight dihapus;
  ryPanelRefresh/ryPanelStats/ryPanelRange/ryPanelSwing/ryMoney dihapus;
  panggilan timer & forward decl dibersihkan (-13.8 KB).
- Sisa objek panel build <=230 disapu sekali per attach (OnInit:
  ObjectsDeleteAll RY2B_ / RY2_P_ / RAYYAN_DASH_) — detach lama juga
  menyapu (OnDeinit).
- Background chart dipaksa kembali ke default MT5 berlatar HITAM:
  CHART_COLOR_BACKGROUND=clrBlack, CHART_COLOR_FOREGROUND=clrLime,
  CHART_COLOR_GRID=clrDimGray (dinyalakan SETELAH ChartApplyTemplate).
  Candle TETAP mengikuti template (EA tidak override warna candle).
- Garis S/R + tag harga skala kanan TETAP ADA (tidak disentuh): S/R =
  OBJ_HLINE BACK=true (di latar), tag kanan tetap front (di luar chart).
- Urutan lapisan (ingat): chart default hitam -> garis S/R di LATAR
  (OBJPROP_BACK=true) -> candle -> tag harga skala kanan (foreground).
  Panel dibangun ulang NANTI di tahap berikutnya (owner: 'tunggu perintah saya').

Build bump 230 -> 231. Slice entry IDENTIK; braces 489/489.

## 36. Build 232 — palet screenshot + tag posisi interaktif — 2026-12-06

Permintaan owner + jawaban ask_user:
1. Candle CUSTOM merah & hijau (setelah bg hitam default MT5):
   CHART_COLOR_CANDLE_BULL/CHART_COLOR_CHART_UP = C'35,195,167' (#23C3A7 teal),
   CHART_COLOR_CANDLE_BEAR/CHART_COLOR_CHART_DOWN = C'242,67,74' (#F2434A merah).
2. Garis S/R + tag harga berwarna di skala kanan (ikut screenshot):
   support M15(solid)/H1(dash)/H4 tetap; warna support C'47,107,255' #2F6BFF,
   resistance C'255,139,0' #FF8B00. Tag harga = kotak solid warna garis +
   teks Arial Black 8pt (putih di biru/teal gelap, navy di oranye/teal).
3. Garis posisi SATU PALET (BUY=SELL): Entry C'47,107,255' (#2F6BFF),
   TP1/TP2 C'35,195,167' (#23C3A7; TP1 dash, TP2 solid), SL C'255,139,0'.
4. Tag KANAN FULL seperti screenshot:
   a. Kotak harga di ujung kanan (semua garis S/R + Entry/SL/TP1/TP2),
      lebar dinamis (Arial Black 8pt), teks putih/navy.
   b. Info box di kiri kotak harga: "ENTRY/SL/TP1/TP2 <layerTag>  <lot>  <P/L>"
      P/L: Entry = P/L float posisi (profit+swap); SL/TP = proyeksi P/L pada
      level tsb ((level-entry)*SYMBOL_TRADE_CONTRACT_SIZE*vol*dir).
   c. Tombol × (OBJ_BUTTON) -> OnChartEvent CHARTEVENT_OBJECT_CLICK ->
      powerClosePosition(ticket,"CHART_X_BUTTON").
   d. De-collision vertikal: ryStackRightBoxes() mengelompokkan objek per base
      (_BOX/_TEXT/_IBOX/_LBL/_BTN), mengurutkan by Y dan memberi gap min 23px
      dengan clamp di bawah chart — tag tidak menumpuk walau 5 layer aktif.
5. BUG FIX PENTING: prune stale di powerUpdateTrailingTPChart membandingkan
   objectName ("..._BOX") dengan keepNames (base) -> kotak harga SELALU
   TERHAPUS tiap refresh (tag tidak pernah tampil). Kini suffix dinormalisasi
   sebelum dibandingkan (_IBOX/_LBL/_BTN/_BOX/_TEXT).
6. Candles shadow ikut warna bull/bear; candle line tidak di-override lagi di tempat lain.

Build bump 231 -> 232. Slice entry IDENTIK; braces 511/511.

## 37. Build 233 — tag harga digeser ke KIRI skala harga — 2026-12-06

Owner: "label garis masih tertutupi di belakang skala harga. perbaiki agar
di lapisan atas."

- Fakta MT5: skala harga (price axis kanan) digambar engine terminal DI ATAS
  objek chart apa pun (ZORDER hanya prioritas klik). Objek TIDAK BISA berada
  di atas skala harga.
- Solusi: semua tag kanan (kotak harga S/R + Entry/SL/TP1/TP2 + info box +
  tombol x) digeser ke tepat di KIRI tepi skala harga. Inset dihitung dinamis
  dari lebar teks bid (7.5px/karakter + 20px, min 64px) — adaptif per simbol
  (XAU/BTC/NAS100) dan per digit harga.
- CHART_FOREGROUND=false tetap di-set di OnInit (objek di depan chart).
- Verifikasi: slice entry IDENTIK; braces 512/512.

Build bump 232 -> 233.

## 38. Build 234 — tag kanan tersegmentasi menutup skala (revisi total #233) — 2026-12-06

Owner: pratinjau mockup build234_preview.png disetujui ("ya sudah sesuai").

- Revisi: kembali ke perilaku build <=232 (kotak harga DI ATAS skala, XDISTANCE=2,
  kotak opaque menutup angka skala). Build 233 (inset kiri) ditolak.
- Kotak harga + sel info tersegmentasi + tombol × dibangun dalam SATU fungsi
  `ryDrawTag` (geometri satu sumber) — bug #232/#233 (teks melayang/terpotong)
  dihilangkan secara desain. `powerRightChartPriceBox`, `ryInfoBoxDraw`,
  `ryRightInset` DIHAPUS.
- Sel per tag (Arial Black, tinggi 24px):
  ENTRY: `ENTRY Ln` (putih/gelap) → lot (putih/biru) → P/L float posisi
  (teal/merah) → × ;  SL: lot (navy/oranye) → P/L proyeksi (merah) → × ;
  TP1: `TP1 Ln lot` (teal/gelap) → proyeksi (teal/merah) → × ;
  TP2: lot (putih/teal) → proyeksi (teal/merah) → × ;  S/R: kotak harga saja
  (support biru teks putih, resistance oranye teks navy). `×` = OBJ_BUTTON
  (tutup seluruh posisi, OnChartEvent CHARTEVENT_OBJECT_CLICK -> powerClosePosition).
  Sel "50%" (TP1) & "1:1" (Entry) DIHAPUS/diganti (EA tidak partial-close; tanpa R:R tetap).
- P/L proyeksi = (level-entry)*SYMBOL_TRADE_CONTRACT_SIZE*vol*arah.
- Garis posisi DI DEPAN candle (BACK=false): Entry biru 3px, TP1 teal DASHDOT 3px,
  TP2 teal solid 3px, SL oranye 3px. S/R & M15 hi/lo juga depan candle.
- Chart: teks skala C'232,232,232' (bukan lime), grid C'38,46,58',
  volume histogram DIHILANGKAN (CHART_SHOW_VOLUMES=CHART_VOLUME_HIDE).
- De-collision vertikal dipertahankan (ryStackRightBoxes + ryTagBase/
  ryTagSuffixOffset, min gap RY_TAG_H+3).
- Verifikasi: braces 515/515; slice entry rules IDENTIK byte vs RAYYAN; compile CI wajib 0 errors.

Build bump 233 -> 234.

## 39. Build 235 — Panel kontrol Pro Light di chart (bitmap BMP + OBJ_LABEL) — 2026-12-06

Permintaan owner: tambahkan panel kontrol identik screenshot referensi
(RAYYAN / POWERFULL, LIVE, MARKET STRUCTURE M15/H1/H4, WINRATE, PROFIT/LOSS,
SESSION STATS, RUNNING LAYERS L1–L5). Format seperti build #222/#226:
aset 32bpp BMP di-embed via #resource (BUKAN PNG — terbukti gagal di terminal
owner pada #226), latar kartu/glow di-bake ke bitmap; teks dinamis via OBJ_LABEL
(Arial Black, teks kecil bold). Aset: mt5/Resources/prolight234/{panel_bg,row_fill}.bmp.

- Harga REALTIME (bid SYMBOL_BID, M15) + spread; struktur M15/H1/H4 dari
  powerConfirmedSwingStructure (cache per bar; 1=Bullish, -1=Bearish, 0=Neutral).
- WINRATE + TOTAL PROFIT/LOSS: closed deals 30 hari, magic EA (logika inti sama dengan
  powerClosedDealStats), cache 30s. Loss ditampilkan "-x.xx USD" gold.
- SESSION STATS: Range/High/Low server day (M15); FLOATING P/L = sum(profit+swap)
  semua posisi magic EA, % vs balance akun, ▲/▼ sesuai tanda.
- RUNNING LAYERS: posisi magic EA simbol ini, L1 tertua .. L5; baris aktif =
  row_fill.bmp + teks teal; baris kosong = ghost row (di-bake di panel_bg).
- Panel dibuat SETELAH garis digambar (timer pertama) → urutan pembuatan MT5
  (temuan #229: ZORDER hanya prioritas klik, bukan visual) menjamin panel DI
  ATAS semua garis chart; garis tetap di DEPAN candle (spesifikasi #234 utuh).
- Ukuran panel 344x572 (top-left, x=8,y=8) — tidak menjangkau dasar chart.
- Posisi label: kanan-anchored x=326 (tidak melewati tepi kartu); teks kecil bold.
- CI: step Compile menyalin mt5/Resources/prolight234/*.bmp ke Experts\prolight234
  (#resource resolusi relatif ke file sumber, error 313 dihindari).
- slice entry IDENTIK byte vs RAYYAN; braces 557/557.

Build bump 234 -> 235.

## 40. Build 236 — Panel kontrol Pro Light (dark navy) — ALGO ON/OFF + reset per ALGO ON — 2026-12-06

Permintaan owner (2026-12-06): lanjut build EA; ganti LIVE -> ALGO ON/OFF; data di-reset
kemudian/awal setiap ALGO ON (data akurat/baru saat algo aktif).

- Aset v10 (prolight234/): panel_bg.bmp dark navy (grid 344x572 + captions + ghost rows),
  row_fill.bmp dark teal, algo_on.bmp / algo_off.bmp (pill 80x24, baked text),
  arc_00..arc_100.bmp (donut WINRATE, langkah 10%, background opaque = INSET cell, no alpha).
- FLOAT & TICKET PEAK digabung 1 kotak 2 sel; SESSION 3 sel (RANGE/HIGH/LOW);
  PRICE+SPREAD 2 sel; WINRATE = donut arc + teks; TOTAL PROFIT/LOSS 2 sel gold.
- MARKET STRUCTURE: candle AKTUAL bar terakhir close per M15/H1/H4 (wick/body/open line,
  hijau bullish/merah bearish) digambar via OBJ_RECTANGLE_LABEL; volume = histogram 14 bar
  (tick volume, batang terakhir cyan) — BUKAN angka; bukan di-bake.
- ALGO ON/OFF = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED); pill bitmap diganti on/off.
- EDGE OFF->ON (dan attach dengan algo ON): GV RY2B_ALGO_ANCHOR = now; GV RY2B_TICKET_PEAK
  = floating sekarang; WINRATE/total P/L dihitung hanya deal sejak anchor (data baru).
  FLOAT realtime; SESSION RANGE = server day M15 (market data, tidak di-reset).
- TICKET PEAK = puncak tertinggi sesi (max floating gabungan posisi magic EA), sejak ALGO ON, GV.
- LOCKED entry slice IDENTIK vs RAYYAN; braces 571/571; #resource 15 (CI copy BMP step tetap).
Build bump 235 -> 236.

## 41. Build 237 — Panel kontrol NATIVE MT5 (TANPA bitmap) — 2026-12-06

Owner feedback (screenshot #236): BMP terlihat pecah/kacau; banyak teks menabrak kotak;
grid tidak sejajar. Keputusan owner: panel kontrol TIDAK perlu format bitmap —
kita kerjakan berurutan dari kode MQ5 yang sudah ada (chart garis & LOCKED slice tetap).

Perbaikan utama #237:
- SEMUA elemen panel = native: OBJ_RECTANGLE_LABEL + OBJ_LABEL (tanpa #resource, tanpa BMP).
- Bug kritis #236: ryRect tidak set OBJPROP_CORNER (default MT5 = CORNER_RIGHT_LOWER) ->
  seluruh rect melompat ke pojok kanan-bawah dan menutupi sel. Kini SEMUA objek set
  CORNER_LEFT_UPPER eksplisit.
- WINRATE: donut bitmap DIBUANG -> big % text + progress bar native (track + fill rect).
- ALGO pill: native rect + label (hijau ALGO ON / merah gelap ALGO OFF).
- Layers: 5 row rect native (active=teal gelap, inactive=cell slate) + teks.
- Font diperkecil/ diukur ulang (PRICE 22, nilai 10-14, caption 6-9) agar tidak menabrak kotak.
- Floating & TICKET PEAK tetap 1 kotak 2 sel; TICKET PEAK tetap GV (reset per ALGO ON).
- LOCKED entry slice IDENTIK vs RAYYAN; braces 565/565.
Build bump 236 -> 237.

## 42. Build 238 — Panel kontrol RESTORE build 201 (asli riwayat obrolan pertama) — 2026-12-06

Owner feedback (screenshot #237): panel kembali dibuat kolom/outline kosong — teks tidak
terbaca, kotak putih, data hilang. Perintah owner: "saya ingin kamu kembalikan panel kontrol
sebelumnya riwayat obrolan pertama kali." Provenance jujur: panel pertama ditemukan lewat
git history (`git log -S "LIVE ACTUAL CANDLES"`) = commit `9369ed8` = **build 201**
(diekstrak ke /tmp/ea201.mq5; heading: "RAYYAN  /  POWERFULL" · "LIVE ACTUAL CANDLES" ·
"SESSION PERFORMANCE" · "RUNNING ENTRY  /  OPEN POSITIONS" · "LIVE FLOAT P/L (MT5)" ·
"SUM OF TICKET PEAKS" · "MARKET STRUCTURE  /  ENTRY STATUS").

Yang DIPULIHKAN (fungsi powerDashboard* build 201, verbatim dari 9369ed8):
- RAYYAN_DASH_*: BG 306x690 solid + TITLE/SYMBOL/QUOTE/SPREAD + pill ALGO ON/OFF
  (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)), LIVE ACTUAL CANDLES (kartu candle aktual
  M15/H1/H4 dari CopyRates: wick/body/open-line + arah + TV tick volume vs maks live),
  SESSION PERFORMANCE (WINRATE/WIN/LOSS dari deal sesi, magic EA, cache 1s/sesi),
  TOTAL ENTRY / CLOSED TRADES, TOTAL PROFIT / TOTAL LOSS, RUNNING ENTRY (posisi live MT5,
  max 5 baris), LIVE FLOAT P/L (MT5) + SUM OF TICKET PEAKS (GV PW_PEAK_NET_<ticket>),
  kartu MARKET STRUCTURE / ENTRY STATUS di kanan panel (swing H4/H1/M15 + status entry live),
  OPEN LAYERS n/5 di kanan-atas. Semua data live MT5, tanpa bitmap.
- Globals statistik (powerDashboardStatsCalcMs/Session/Entries/Wins/Losses/Profit/Loss),
  powerDashboardNeedsRefresh, struktur cache (powerDashboardStructureBar/Value), forward
  declarations, invalidation statistik di OnTradeTransaction (deal POWERFULL baru) dan di
  dua titik reset sesi (zero powerDashboardStatsCalcMs bersama powerStatsCalcMs).
- ZORDER 10050 (label) / 2147483647 (kotak) = di atas garis chart — persis perilaku build 201.
- Object purge RAYYAN_DASH_* di OnInit/OnDeinit sudah ada sejak lama — dipertahankan.
  Purge RY2B_/RY2_P_ lama dipertahankan (membersihkan sisa artefak build #236/#237 di chart user).

Yang TIDAK ikut dipulihkan / tidak diubah (batasan owner: HANYA panel kontrol; chart & garis terkunci):
- Chart & garis (LOCKED) tidak disentuh; slice entry LOCKED **IDENTIK byte vs RAYYAN** (diverifikasi).
- Pengaturan warna chart build 201 (CHART_COLOR_*) TIDAK dipulihkan (chart kini MT5-default, terkunci).
- powerRightChartPriceLabel build 201 TIDAK dipulihkan (hanya dipakai powerPublishState build 201;
  RAYYAN memakai tag harga kanan sendiri sejak build 234).
- powerAlgoTradingEnabled / powerLiveCandleDirection build 201 IDENTIK dengan yang sudah ada di EA —
  tidak digandakan (diverifikasi identik).
- Build #236 (bitmap) dan #237 (native redesign) DITOLAK owner; keduanya bukan basis desain —
  hanya digantikan blok panelnya; chart/garis/locked slice tidak disentuh.
- Panel 201 dipanggil seperti aslinya: powerDashboardRefresh(powerDashboardNeedsRefresh)
  dari OnTimer/OnInit path — refresh 100 ms, bukan di jalur tick transaksi.
Build bump 237 -> 238.

## 43. Build 239 — Sinkronisasi data live: pending LIMIT digambar, TP1/TP2 aktif sejak entry, S/R selaras strategi — 2026-12-07

Owner (2026-12-07): "sekarang kita lanjut sinkronkan semua data live ketika algo on.
support dan resisten dinamis M15 H1. dan garis entry TP1 TP2 SERTA SL aktif ketika ada entry."

Perubahan (HANYA di area chart/penggambaran — strategi LOCKED tidak disentuh, slice entry IDENTIK):
- **Pending LIMIT kini tergambar di chart**: garis ENTRY (biru, DASH 2px) + garis SL broker (oranye,
  DASH 2px) + tag bertuliskan "BUY/SELL LIMIT" + "PENDING" + volume. Tag punya tombol x (hapus manual).
  Hilang otomatis saat order terisi/dibatalkan (sweep RAYYAN_RIGHT_PRICE_* yang sudah ada).
  Pending LIMIT memang TANPA TP di broker (TP virtual setelah fill) — tidak dipaksakan.
- **Garis TP1/TP2 AKTIF sejak entry** (sebelumnya: baru muncul setelah favourableMove>0, yaitu
  setelah harga bergerak menguntungkan minimal 1 tick). Rumus strategi TIDAK berubah:
  tp1 = entry + 0,65 x favourableMove (mengikuti puncak), tp2 = trail 1,50 (POWERFULL_TP2_TRAIL_PRICE_DISTANCE) / frozen.
  Sebelum ada pergerakan favorit, garis TP1 berada tepat di harga entry (dash-dot teal); TP2 selalu tergambar.
  Gerbang PW_TP_ACTIVE_ hanya dihapus dari penggambaran; GV itu tetap ditulis seperti sebelumnya.
- **S/R dinamis M15 & H1 (dan H4) disinkronkan dengan strategi**: sumber level kini
  powerLatestSwingLevels() — fractal 2-2 terkonfirmasi terbaru, window 100 bar — fungsi yang SAMA
  yang dipakai exit dinamis TP (dynamicLevelBroken) dan konfirmasi struktur. Fallback ke implementasi
  lama (rySwingLevels / ryRecentExtremes) bila swing tidak ditemukan.
- Semua tetap refresh di timer 50 ms (OnTimer StandaloneD1Mode: manage → powerUpdateTrailingTPChart → dashboard),
  jadi data chart selalu live selama chart berjalan — ALGO ON maupun OFF (posisi/pending yang masih terbuka
  tetap terlihat saat ALGO OFF; panel & sesi tetap di-reset pada tepi ALGO ON seperti biasa).
- powerDrawTagLine kini menerima parameter gaya garis opsional (default STYLE_SOLID; pending = STYLE_DASH).
- powerLatestSwingLevels di-forward-declare sebelum ryChartSRDraw.
- TIDAK: strategi entry, LOCKED slice, TP/SL, panel, dan chart LOCKED tidak diubah (slice entry IDENTIK byte vs RAYYAN).

Catatan strategi (BELUM dikerjakan — menunggu persetujuan per item, lihat BUILD_201_REVIEW.md Temuan A–K):
paling relevan untuk "perbaiki strategi EA" dari daftar tersebut: B (tiebreak SL pasca-fill, di dalam LOCKED),
E (beban komputasi per-tick di jalur manajemen + cache per-candle), I (recovery gate dihitung tak dipakai),
K (retry close TP1/TP2 tanpa throttle), J (akumulasi GlobalVariable), A (dead code/purge chart di OnDeinit).
Item K dan E saya rekomendasikan pertama; item di dalam LOCKED tidak akan disentuh tanpa izin eksplisit.
Build bump 238 -> 239.

## 44. Build 240 — Hapus jejak LOSS_RESCUE + sapu sampah GlobalVariable — 2026-12-07

Owner (2026-12-07): "perbaiki semuanya hapus jejak loss_rescue dan hapus sampah menumpuk."

Perubahan (hygiene; tanpa sentuh strategi — LOCKED slice IDENTIK byte vs RAYYAN):
- FUNGSI BARU powerSweepSessionGarbage() — dipanggil sekali saat attach dan pada setiap
  powerSessionStartNew(). Menghapus:
  (1) SEMUA GlobalVariable dengan prefix mekanisme mati (tidak pernah di-set EA ini):
      PW_LR_* (LOSS_RESCUE), PW_RISK_*, PW_A5_*, PW_HBAR_, PW_PROFIT_FLOOR_ (Profit Lock lama),
      PW_TP_ACTIVATION_PRICE_.
  (2) PW_SID_<pid> / PW_SID_SEQ_<pid> / PW_TCTX_<pid> HANYA untuk positionId yang TIDAK
      sedang terbuka (posisi yang masih terbuka tetap dipakai laporan; sesi lama/tertutup
      tidak lagi menumpuk — laporan sesi lama sudah ditulis saat finish).
  (3) PW_DEAL_<deal> yang lebih tua dari 30 hari (nilai = TimeCurrent() deal saat transaksi).
- powerClosePosition: daftar per-ticket cleanup dipangkas dari 32 kunci legacy menjadi 10 kunci
  yang memang dipakai EA ini (termasuk PW_HMODE_ live TREND_HOLD — sebelumnya sempat keliru
  dimasukkan ke sweep, sudah diperbaiki: PW_HMODE_ TIDAK disapu global).
- powerManagePositions: blok penghapusan legacyRescueKeys (8 kunci PW_LR_* per ticket) DIHAPUS —
  digantikan sapu global; komentar Build 204/240 dikoreksi. Blok "Legacy $2-$20 Profit Lock"
  per-ticket juga dihapus (disapu global).
- Prefix objek chart RAYYAN_PROFIT_LOCK_ di sweeper powerUpdateTrailingTPChart DIPERTAHANKAN
  (itu pembersih objek Profit Lock sisa build lama — bukan fitur).
- PW_PEAK_<ticket> dibaca (laporan) tapi tidak pernah di-set — dibiarkan; dihapus per-ticket
  saat close (harmless exact-match; tidak disapu prefix karena bentrok dengan PW_PEAK_NET_ live).
- Status: braces 558/558; tidak ada double-definition; LOCKED slice IDENTIK byte vs RAYYAN.

Catatan jujur: GlobalVariable yang SUDAH menumpuk di terminal Anda TIDAK hilang hanya dengan
update EA — build ini menyapunya otomatis pada saat attach / awal sesi ALGO ON berikutnya.
Untuk sapu instan tanpa menunggu: matikan/hidupkan Algo Trading atau re-attach EA setelah
menginstal build 240. Terminal -> Tools -> Global Variables dapat diverifikasi manual.
Build bump 239 -> 240.

## 45. Build 241 — FIX Build 240 (CI compile gagal) — 2026-12-07

Build 240 (PR #63, run 47733792581) **GAGAL compile MetaEditor** dan TIDAK boleh dipakai:
satu baris `powerSweepSessionGarbage();` terlanjur disisipkan DI ANTARA `if (StandaloneD1Mode) Print(...)`
dan `else Print(...)` — `else` menjadi tanpa `if` (metaeditor error). Deteksi kesalahan saya sendiri:
braces 558/558 dan LOCKED slice identik TIDAK cukup menangkap kesalahan struktural ini.

Perbaikan Build 241 (PR baru): sweep dipanggil tepat SETELAH statement if/else di OnInit.
Seluruh isi Build 240 (powerSweepSessionGarbage, cleanup per-ticket 32→10, penghapusan
legacyRescueKeys & blok Profit Lock per-ticket) dipertahankan apa adanya.
Pelajaran dicatat: pengecekan "braces seimbang" ≠ validasi sintaks; untuk sisipan antar-statement
wajib inspeksi konteks pemanggil (CI adalah verifikator sebenarnya — jangan klaim sebelum hijau).
Build bump 240 -> 241.

## 46. Build 242 — OWNER-LOCK struktur membaca histori tertutup (syarat 1, owner 2026-12-08) — 2026-12-08

Owner (2026-12-08): "saya minta kamu (kunci) struktur M15 H1 H4 karna membaca riwayat candle di mt5.
bukan menunggu dulu candle yang akan terbentuk setelah algo on. dan itu bisa membutuhkan waktu
beberapa hari jika H4 menunggu candle baru terbentuk. saya minta ini pastikan terkunci.
1 syarat ini sudah selesai. kita lanjut tahap berikut ya."

Status: SYARAT 1 = SELESAI / TERKUNCI. Tidak ada perubahan perilaku — hanya penanda OWNER-LOCK
di kode + dokumentasi ini. Verifikasi: LOCKED entry slice IDENTIK byte vs RAYYAN; braces 558/558.

Aturan yang DIKUNCI (tidak boleh diubah tanpa persetujuan eksplisit owner):
- powerConfirmedSwingStructure(symbol, tf) membaca MAKSIMAL 180 candle TERTUTUP
  (CopyRates shift=1; candle live tidak ikut). Loop berhenti begitu 2+2 pivot terkonfirmasi.
  Nilai 180 hanya pagar atas pencarian, bukan target tunggu.
- M15 dihitung live pada tiap pemanggilan dari histori tertutup; H1/H4 di-cache per bar H1/H4
  dan langsung tersedia saat attach/ALGO ON dari data historis (syarat Bars>=20 & SERIES_SYNCHRONIZED).
- DILARANG mengubah semantik menjadi "tunggu candle baru setelah algo ON" (H4 menunggu formasi
  candle baru bisa berhari-hari — ditolak owner).
- Jika histori terminal belum tersereal dari broker (mis. terminal baru/jaringan lambat), struktur
  mengembalikan 0 (belum terkonfirmasi) sampai data historis tiba — itu satu-satunya "menunggu",
  dan itu menunggu data lama, bukan candle baru.

Tahapan berikutnya MENUNGGU arah owner — item strategi lainnya (Temuan A/B/E/I/J/K) tetap
membutuhkan persetujuan per item; syarat ini tidak menyentuh satupun dari mereka.
Build bump 241 -> 242 (annotations only; .ex5 identik perilakunya — re-attach TIDAK wajib
kecuali owner ingin nomor build seragam).

## 47. Build 243 — TEST MODE syarat 2: LAPIS 4 (kandidat live / warna candle) dinonaktifkan — 2026-12-08

Owner (2026-12-08): "non aktifkan dulu ini saya mau uji tanpa ini: LAPIS 4 — Kandidat live (extreme & warna candle)".

Saklar baru: input bool TestDisableLiveCandleGates=true (default untuk uji).
false = perilaku LOCKED normal (tidak ada perilaku tersembunyi; kedua jalur ada di kode).

Yang DINONAKTIFKAN di mode uji (hanya jika TestDisableLiveCandleGates=true):
- Kandidat extreme live tidak lagi menjadi syarat: BUY arm di candleLow / SELL arm di candleHigh
  setiap tick (perlu untuk mesin weakening LAPIS 5 tetap bekerja), tanpa syarat "extreme baru",
  tanpa syarat harga lebih baik (layer 2+), tanpa syarat candleLow<candleOpen (BUY) / candleHigh>candleOpen (SELL).
- Warna candle M15 hidup tidak lagi syarat: BUY tidak perlu MERAH, SELL tidak perlu HIJAU.
- buyAtLiveWick/sellAtLiveWick: hanya direction + cap + half-tick touch.

Yang TETAP AKTIF (tidak disentuh): struktur H4/H1/M15 terkonfirmasi (syarat 1, OWNER-LOCKED),
blackout 40 dtk terakhir M15, DemoOnly, hedging, PowerfullStopLossMoney>0, layer cap,
basket satu arah, retry suppression 2000 ms, SL conversion gate, seluruh manajemen exit TP1/TP2/SL,
panel, chart.

PERINGATAN UJI: tanpa syarat harga lebih baik, layer 2+ bisa di-stack berturut-turut
pada harga hampir sama — bila ingin uji konservatif, set StandaloneMaxLayers=1 dulu.

Verifikasi: braces 564/564; tidak ada double-definition; tidak ada variabel tak terpakai.
Catatan jujur: slice LOCKED BERUBAH kali ini — perubahan diblok dengan if(TestDisableLiveCandleGates)
sehingga jalur normal tetap tertulis asli; bukan IDENTIK vs RAYYAN by design.
Build bump 242 -> 243.

## 48. Build 244 — TEST MODE syarat 3: manajemen tick #198 utk layer 2+ dikembalikan — 2026-12-08

Owner (2026-12-08): "saya mau entry lebih baik ... CATATAN: SAYA MINTA MASIH GUNAKAN MANAJEMEN
TICK UNTUK LAYER SELANJUTNYA."

Koreksi terhadap Build 243: di mode uji, layer 2+ sekarang WAJIB melewati manajemen tick #198
(ask lebih rendah >=0,5 tick utk BUY / bid lebih tinggi utk SELL dari entry terakhir same-side).
Layer 1 bebas (seperti mode uji). Warna candle M15 & syarat extreme live TETAP nonaktif (seperti
permintaan sebelumnya). Jalur LOCKED normal (TestDisableLiveCandleGates=false) tidak berubah sama
se kali vs Build 242.

Logika mode uji sekarang (read-only):
  buyReady  = struktur==+1 && armed && buyWickWeakening && (buyN==0 || buyLayerPriceImproved) && buyN<cap
  sellReady = struktur==-1 && armed && sellWickWeakening && (sellN==0 || sellLayerPriceImproved) && sellN<cap

Trade-off jujur: layer berikutnya hanya boleh terbuka bila harga memberi jarak >=0,5 tick lebih
baik dari fill sebelumnya — tidak lagi stack di harga sama; tetap bisa berturut-turut cepat di
fast market (itu sifat <> manajemen tick #198 yang memang per-tick). Kalau owner mau jarak minimum
antar-layer lebih besar atau jeda waktu minimum antar-layer, itu syarat baru yang butuh perintah.

Verifikasi: braces 564/564 (tidak ada blok baru); perintah owner didokumentasikan.
Build bump 243 -> 244.

## 49. Build 245 — TEST MODE syarat 4: layer 2+ WAJIB jarak pelemahan candle adaptive — 2026-12-08

Owner (2026-12-08): "gunakan pelemahan candle" sebagai jarak minimum antar-layer
(konteks: jarak minimum antar-layer lebih besar / jeda waktu minimum antar-layer — owner
memilih varian jarak yang digerakkan oleh pelemahan candle; jeda waktu TIDAK ditambahkan).

Perubahan mode uji (TestDisableLiveCandleGates=true): layer 2+ SEKARANG memerlukan
  BUY : tick.ask <= latestBuyLayerEntry - adaptiveWeakeningDistance
  SELL: tick.bid >= latestSellLayerEntry + adaptiveWeakeningDistance
adaptiveWeakeningDistance = ceil(0,25% x live M15 range / tickSize) tick — metrik yang SAMA
dengan trail weakening (minimum 1 tick, maksimum 4 tick). Layer 1 tetap bebas.
Warna candle & syarat extreme live tetap NONAKTIF di mode uji.
Jalur LOCKED (false) tidak berubah vs Build 242.

Tafsir jujur: "pelemahan candle" saya artikan sebagai pelemahan HARGA adaptive dari fill terakhir
(bukan jeda detik, bukan jarak $ tetap). Jeda waktu minimum antar-layer BELUM ada — kalau mau,
butuh perintah eksplisit. Jarak ini tetap per-tick (manajemen tick) tapi LEBIH BESAR dari 0,5 tick
sebelumnya dan adaptif: di volatilitas besar jaraknya ikut besar (sampai 4 tick).

Verifikasi: braces 564/564. Build bump 244 -> 245.

## 50. Build 246 — TEST MODE syarat 5: layer 2+ HANYA saat candle M15 hidup berbalik arah — 2026-12-08

Owner (2026-12-08): "mis. candle harus berubah warna, atau retrace 1 candle penuh sebelum layer
berikutnya) — jelaskan, itu baru. LAYER PERTAMA SUDAH OPEN (M15 H1 H4 STRUKTUR MENDUKUNG).
KETIKA M15 CANDLE AKTUAL BERUBAH BERLAWANAN ARAH BARU TERJADI LAYER 2 DAN SETERUSNYA."

Perubahan mode uji (TestDisableLiveCandleGates=true): layer 2+ sekarang diwajibkan
LIVE M15 CANDLE BERLAWANAN ARAH terhadap basket:
  BUY basket (buyN>=1): live candle M15 harus MERAH  (entryM15Direction < 0)
  SELL basket (sellN>=1): live candle M15 harus HIJAU (entryM15Direction > 0)
Layer 1 tetap bebas (struktur searah saja). Warna LIVE hanya menjadi syarat layer 2+;
masih tanpa jarak (adaptive gap Build 245 DIHAPUS — digantikan aturan flip ini).

Semantik jujur "berubah berlawanan arah": dinilai dari candle live saat evaluasi tick
(copy rate candle live). Tidak ada histori "kapan warna berubah" — kalau candle live hijau
-> merah paruhjalan, layer 2 langsung boleh (itulah pelemahan candle yang dimaksud owner).
Jeda waktu / 1-candle penuh retrace TIDAK ditambahkan.

Jalur LOCKED (false) tidak berubah vs Build 242.
Build bump 245 -> 246.

## 51. Build 247 — TEST MODE syarat 6: layer 2+ WAJIB flip warna candle + pelemahan adaptive — 2026-12-08

Owner (2026-12-08): "saya mau harus ada pelemahan candle untuk entry layer selanjutnya.
dan ini kan sudah saya minta sebelumnya..kamu paham tidak."

Koreksi terhadap Build 246 (warna flip saja — TIDAK cukup): layer 2+ sekarang WAJIB
  (a) candle M15 hidup BERBALIK ARAH melawan posisi basket (BUY=RED / SELL=GREEN), DAN
  (b) harga melemah dari fill terakhir minimal sebesar adaptiveWeakeningDistance
      (ceil(0,25% x live M15 range / tickSize), min 1, maks 4 tick) —
      metrik PELEMAHAN CANDLE yang sama, manajemen tick, bukan retrace 1 candle penuh,
      bukan jeda waktu.
Layer 1 tetap bebas (struktur H4/H1/M15 searah).

Kronologi jujur: 245 = jarak adaptive saja; 246 = flip warna saja; 247 = keduanya
(ini permintaan owner yang konsisten sejak awal). Catatan tersimpan agar tidak
diulang: artefak-dokumen 247 di atas menjelaskan kenapa nomor build tidak kontigu.

Jalur LOCKED (TestDisableLiveCandleGates=false) tidak berubah vs Build 242.
Build bump 246 -> 247.

## 52. Build 248 — FIB_STRUCTURE: PIP->$, 1000-poin dihapus, TREND_HOLD TP1/TP2, chart ENTRY/TP1/TP2/SL; CI compile pertama — 2026-12-08

Owner (2026-12-08): "tambahkan [entry line]. jika selesai di terapkan semua lanjut build EA
RayyanD1Standalone_127_BACKUP_FIB_STRUCTURE.mq5".

Perubahan pada RayyanD1Standalone_127_BACKUP_FIB_STRUCTURE (EA cadangan, arsip backup lineage #127):
1. Semua input PIP dihapus -> PowerfullStopLossMoney (SL $ per posisi, 0 = blok entry;
   konversi $->jarak harga via tick value x volume, sama seperti RayyanM15_entry Build 207+).
2. Gerbang "Open->extreme minimum 1000 poin" DIHAPUS sepenuhnya (input
   PowerfullMinExtremeDistancePoints, syarat arming, dan re-check di buyReady/sellReady).
3. TREND_HOLD memiliki TP1 & TP2 — port verbatim dari RayyanM15_entry.mq5 (TP1 = close penuh
   35% retracement dari puncak; TP2 = trail 1.50 di belakang harga / frozen saat M15 melemah
   + struktur gagal; keys PW_TP1_PEAK_PRICE_/PW_TP2_* sama). Aktif dari cabang
   mode==POWERFULL_MODE_TREND_HOLD; LOSS_RESCUE state machine TIDAK disentuh.
4. Chart: garis ENTRY (gold, solid), TP1 (biru, dash), TP2 (oranye-merah; pindah ke frozen
   price saat frozen), SL (oranye; dari POSITION_SL di broker) + label harga; sweep stale.
5. CI: FIB_STRUCTURE pertama kali dikompilasi MetaEditor di workflow ini (warnings = failure);
   artifact baru RAYYAN-FIB-STRUCTURE-EA-BUILD-<n>. M15_entry.mq5 TIDAK berubah.

Verifikasi lokal: braces 563/563; tidak ada double-definition. CI adalah verifikator.
Catatan jujur: file ini sebelumnya TIDAK pernah dikompilasi di CI; potensi error/warning ada.
