# Issue: Pembaruan UI/UX & Fitur POS Jou Coffee – PRD v3.0

> **Tujuan Dokumen:**
> Dokumen ini berisi perencanaan tingkat tinggi untuk implementasi fitur-fitur baru dan pembaruan tampilan aplikasi POS Jou Coffee (Flutter). Dokumen ini ditujukan bagi programmer junior atau model AI yang akan mengerjakan implementasinya.
>
> **Stack:** Flutter (mobile – Android/tablet), Backend Flask, Database MySQL (online) + SQLite (offline).
>
> **Branch aktif:** `edit_frontend`

---

## Daftar Fitur yang Harus Dikerjakan

1. [Halaman POS – Tambah Nama Pelanggan & Sinkronisasi](#1-halaman-pos)
2. [Halaman Laporan – Restrukturisasi 4 Tab](#2-halaman-laporan-4-tab)
   - 2.1 Laporan Penjualan
   - 2.2 Laporan Pengeluaran
   - 2.3 Summary Kas
   - 2.4 Summary Penjualan
3. [Halaman Kelola – 7 Halaman Terpisah](#3-halaman-kelola-7-halaman-terpisah)
   - 3.1 Manajemen Menu
   - 3.2 Manajemen Bahan Baku
   - 3.3 Manajemen Resep
   - 3.4 Manajemen Stok
   - 3.5 Meja dan QR
   - 3.6 Manajemen Channel
   - 3.7 Manajemen Akun
4. [Aturan Hak Akses](#4-aturan-hak-akses)
5. [Integrasi Backend & Database](#5-integrasi-backend--database)
6. [Aturan Layout & Tampilan](#6-aturan-layout--tampilan)

---

## 1. Halaman POS

### Fitur yang Ditambah / Diperbarui

#### 1.1 Nama Pelanggan pada Setiap Transaksi
- Tambahkan input **Nama Pelanggan** di halaman POS, wajib diisi sebelum transaksi bisa diproses.
- Nama pelanggan harus tersimpan di setiap data transaksi dan tampil di struk.
- Nama pelanggan juga digunakan di laporan (Top 10 Pelanggan).

#### 1.2 Sinkronisasi Tampilan POS dengan Modul Lain
- **Stok:** Produk yang stok bahan bakunya habis harus tampil label **"Stok habis"** dan tidak bisa dipilih.
- **Suhu (Tipe):** Setiap menu yang dipilih harus bisa dipilih tipe-nya: **Hot / Iced / Umum** (sesuai konfigurasi resep).
- **Channel (Metode Pembayaran):** Metode pembayaran di POS (Cash/QRIS/lainnya) harus sinkron dengan data Channel yang dikonfigurasi di Kelola.
- **Diskon:** POS harus mendukung input diskon per transaksi.
- **Struk:** Struk yang dicetak harus memuat: Nama Pelanggan, Tipe Suhu per item, Metode Pembayaran, Diskon, dan Invoice.

---

## 2. Halaman Laporan (4 Tab)

> Halaman Laporan diakses oleh semua role. Kasir hanya bisa **melihat**, tidak bisa menghapus/edit.

Struktur halaman Laporan terdiri dari **4 tab navigasi** di dalam satu halaman:

---

### 2.1 Tab 1 – Laporan Penjualan *(Tab Utama / Default)*

**Filter yang Tersedia:**
- Filter Tanggal & Jam: pilihan per hari, per minggu (pilih rentang tanggal dalam minggu), per bulan
- Filter Metode Pembayaran (Cash / QRIS / semua)
- Filter Tipe Suhu (Hot / Iced / semua)
- Tombol **Reset Penjualan** *(hanya Admin/Superadmin)*

**Kartu Ringkasan (Summary Cards):**
- Total Transaksi
- Total Pendapatan
- Rata-rata/Hari
- Penjualan Hot
- Penjualan Iced
- Per Metode: Total Cash & Total QRIS

**Tabel Transaksi:**

| Kolom | Keterangan |
|---|---|
| Tanggal | Tanggal transaksi |
| Waktu | Jam transaksi |
| Invoice | Nomor invoice |
| Menu | Nama menu yang dibeli |
| Qty | Jumlah item |
| Harga | Harga satuan |
| Total | Total bayar |
| Diskon | Nominal diskon |
| Tipe Suhu | Hot / Iced |
| Metode | Cash / QRIS |
| Aksi | Lihat detail, Cetak Ulang, Kirim ke WA |

**Kolom Aksi berdasarkan Role:**
- **Hapus** – hanya Admin/Superadmin
- **Edit** – hanya Admin/Superadmin
- **Cetak Ulang** – semua role
- **Kirim ke WA** – semua role

---

### 2.2 Tab 2 – Laporan Pengeluaran

**Filter yang Tersedia:**
- Tipe Pengeluaran: **Umum/Lainnya** atau **Bahan Baku**
- Filter Tanggal & Jam (sama seperti tab 1)
- Tombol **Reset Pengeluaran** *(hanya Admin/Superadmin)*

**Form Tambah Pengeluaran** *(hanya Admin/Superadmin):*
- Tanggal (jam otomatis dari perangkat)
- Nama Pengeluaran
- Jumlah (Rp)
- Keterangan
- Sumber Dana
- Tombol: Batal / Simpan

**Kartu Ringkasan:**
- Total Pengeluaran

**Tabel Pengeluaran:**

| Kolom | Keterangan |
|---|---|
| Tanggal | Tanggal pengeluaran |
| Waktu | Jam pengeluaran |
| Nama | Nama pengeluaran |
| Username | Username yang login saat input |
| Keterangan | Catatan tambahan |
| Sumber | Sumber dana (Cash/QRIS/dll) |
| Aksi | Hapus / Edit *(Admin/Superadmin)* |

---

### 2.3 Tab 3 – Summary Kas

**Filter & Ekspor:**
- Filter Tanggal & Jam (sama seperti tab 1)
- Tombol **Download PDF/CSV**

**Kartu Ringkasan Keuangan:**
- Total Penjualan
- Total HPP (Harga Pokok Produksi)
- Laba Kotor
- Total Pengeluaran
- Laba Bersih
- Total Transaksi

**Form Pindah Dana:**
- Tanggal, Dari Sumber, Ke Sumber, Jumlah (Rp), Keterangan
- Tombol: Proses Pindah Dana
- Riwayat Pindah Dana (tabel di bawah form)

**Form Tambah Dana:**
- Tanggal, Sumber Dana, Jumlah (Rp), Keterangan
- Tombol: Proses Tambah Dana
- Riwayat Tambah Dana (tabel di bawah form)

**Kas Per Metode Pembayaran:**
- Total Cash
- Total QRIS

**Ringkasan Saldo:**
- Total Saldo Keseluruhan
- Total Fee Channel
- HPP Efektif (HPP Produksi + Fee Channel)

**Kas Net Per Sumber Dana:**

| Sumber | Saldo Akhir | Penjualan | Belanja |
|---|---|---|---|
| Cash | ... | ... | ... |
| QRIS | ... | ... | ... |

---

### 2.4 Tab 4 – Summary Penjualan

**Filter yang Tersedia:**
- Filter Tanggal & Jam (sama seperti tab 1)

**Kartu Ringkasan:**
- Total Transaksi
- Total Item
- Total Pendapatan
- Rata-rata Transaksi
- Rata-rata/Hari
- Total Penjualan Hot
- Total Penjualan Iced

**Grafik:**
- **Bar Chart** – Sumbu X: Nama Menu, Sumbu Y: Pendapatan (Rp, kelipatan 10.000, maks 10 tingkatan, disesuaikan dengan skala data)
- **Pie Chart** – Perbandingan Hot vs Iced

**Peringkat:**
- Top 10 Menu (berdasarkan penjualan)
- Top 10 Pelanggan (berdasarkan frekuensi/jumlah transaksi)

---

## 3. Halaman Kelola (7 Halaman Terpisah)

> Halaman Kelola hanya bisa diakses oleh **Admin** dan **Superadmin**.
>
> **Pola navigasi:** Dari halaman utama Kelola, klik salah satu fitur → pindah ke halaman fitur tersebut (halaman penuh). Navbar/bottom bar tetap menampilkan posisi di "Kelola". Setiap fitur = 1 halaman terpisah.

---

### 3.1 Manajemen Menu

**Fungsi Utama:**
- Tampilkan daftar semua menu (nama, harga jual, kategori, status aktif/nonaktif)
- Tambah menu baru
- Edit menu yang sudah ada
- Hapus / nonaktifkan menu

**Sub-fitur: Setting Harga Jual**
- Harga jual bisa diatur manual atau otomatis dari HPP + markup (persentase)
- Pembulatan harga jual bisa dikonfigurasi (misal ke ratusan atau ribuan terdekat)

---

### 3.2 Manajemen Bahan Baku

**Fungsi Utama:**
- Tampilkan daftar bahan baku (nama, satuan, stok saat ini, HPP per satuan)
- Tambah bahan baku baru
- Edit data bahan baku
- Hapus bahan baku

**Sub-fitur: Push ke Stok**
- Tombol atau aksi untuk memindahkan/menambahkan bahan baku langsung ke modul Stok

---

### 3.3 Manajemen Resep

**Fungsi Utama:**
- Tampilkan daftar resep yang terdaftar per menu
- Tambah resep baru (tautkan bahan baku + jumlah per sajian)
- Edit resep yang ada
- Hapus resep

**Tipe Resep:**
- **Umum** – berlaku untuk semua tipe suhu
- **Hot Only** – hanya untuk minuman Hot
- **Iced Only** – hanya untuk minuman Iced

---

### 3.4 Manajemen Stok

**Fungsi Utama:**
- Tampilkan stok semua bahan baku saat ini
- **Tambah Stok** – input penambahan stok (nama bahan, jumlah, tanggal)
- **Reset Stok** – kembalikan stok ke nol atau ke nilai awal
- Label **"Stok habis"** otomatis tampil ketika stok suatu bahan baku = 0
- **Peringatan stok rendah** – tampil indikator kuning/peringatan jika stok ≤ 20% dari jumlah normal

---

### 3.5 Meja dan QR

**Fungsi Utama:**
- Tampilkan daftar meja yang terdaftar (nama/nomor meja, QR code-nya)
- Tambah meja baru
- Edit nama/nomor meja
- Hapus meja

**Sub-fitur QR Code:**
- Setiap meja memiliki QR Code unik
- QR bisa disimpan sebagai gambar atau diunduh langsung dari aplikasi

---

### 3.6 Manajemen Channel

**Fungsi Utama:**
- Tampilkan daftar channel pembayaran (Cash, QRIS, dll)
- Tambah channel baru
- Edit channel (nama, kode, persentase komisi/fee)
- Hapus channel

**Data per Channel:**
- Nama channel
- Kode channel
- Persentase komisi/fee

---

### 3.7 Manajemen Akun *(Superadmin Only)*

**Fungsi Utama:**
- Tampilkan daftar semua akun pengguna
- Tambah akun baru
- Edit akun (nama, username, password, role)
- Hapus akun

**Hak Akses per Akun:**
- Role yang tersedia: **Superadmin**, **Admin**, **Kasir**
- Setiap role memiliki batasan akses yang berbeda (lihat bagian Aturan Hak Akses)

---

## 4. Aturan Hak Akses

| Fitur / Halaman | Superadmin | Admin | Kasir |
|---|---|---|---|
| Halaman POS | ✅ | ✅ | ✅ |
| Laporan Penjualan – lihat | ✅ | ✅ | ✅ |
| Laporan Penjualan – hapus/edit | ✅ | ✅ | ❌ |
| Reset Penjualan | ✅ | ✅ | ❌ |
| Laporan Pengeluaran – lihat | ✅ | ✅ | ✅ |
| Tambah/Edit/Hapus Pengeluaran | ✅ | ✅ | ❌ |
| Reset Pengeluaran | ✅ | ✅ | ❌ |
| Summary Kas & Penjualan | ✅ | ✅ | ✅ |
| Download PDF/CSV | ✅ | ✅ | ✅ |
| Halaman Kelola (semua sub-halaman) | ✅ | ✅ | ❌ |
| Manajemen Akun | ✅ | ❌ | ❌ |

---

## 5. Integrasi Backend & Database

### 5.1 Endpoint Backend (Flask) yang Perlu Ditambah/Diperbarui

Berikut adalah daftar **area** endpoint yang perlu ditinjau dan dilengkapi:

- **Transaksi:** Tambah field `customer_name`, `discount`, `temperature_type` pada setiap transaksi baru/lama
- **Laporan Penjualan:** Endpoint filter berdasarkan tanggal, metode pembayaran, tipe suhu; endpoint hapus/edit transaksi
- **Pengeluaran:** Endpoint CRUD pengeluaran dengan field tipe (Umum/Bahan Baku) dan sumber dana
- **Summary Kas:** Endpoint agregasi kas (penjualan, pengeluaran, pindah dana, tambah dana) per periode
- **Summary Penjualan:** Endpoint agregasi per menu, per pelanggan, grafik data
- **Resep:** Endpoint CRUD resep dengan tipe (Umum/Hot/Iced)
- **Stok:** Endpoint tambah stok, reset stok, indikator stok habis/rendah
- **Channel:** Endpoint CRUD channel dengan field komisi
- **Meja/QR:** Endpoint CRUD meja dan generate QR

### 5.2 Pemetaan Fitur ke Database Saat Ini

> Gunakan model dan migrasi di backend sebagai acuan. Jangan membuat tabel atau
> field baru sebelum memastikan data tersebut belum tersedia dengan nama lain.

| Kebutuhan | Tabel yang digunakan | Data utama |
|---|---|---|
| Menu dan harga | `categories`, `menus`, `menu_variants`, `menu_channel_prices` | Kategori, kode menu, tipe suhu, harga, varian, harga per channel |
| Resep dan bahan baku | `recipes`, `recipe_items`, `ingredients`, `units` | Tipe resep, bahan, satuan, dan jumlah per sajian |
| Stok | `stock_balances`, `stock_movements`, `stock_opnames`, `stock_opname_items`, `stock_additions`, `purchases`, `purchase_items` | Saldo, riwayat perubahan, stok opname, dan pembelian |
| Transaksi | `orders`, `order_items`, `payments` | Nama pelanggan dan diskon di pesanan; suhu dan detail item di item pesanan; pembayaran di tabel pembayaran |
| Pengeluaran | `expenses`, `expense_categories` | Nama, tipe pengeluaran, sumber dana, jumlah, catatan, dan tanggal |
| Kas | `cash_shifts`, `cash_movements`, `fund_transfers`, `fund_additions` | Shift kas, pergerakan, pemindahan, dan penambahan dana |
| Channel | `sales_channels`, `menu_channel_prices` | Nama, kode, persentase komisi, dan harga menu per channel |
| Meja dan akun | `tables`, `users`, `roles`, `permissions`, `user_permissions` | Identitas meja/QR dan akun beserta hak akses |

Sebelum implementasi, cocokkan pemetaan ini dengan model backend dan migrasi
terbaru. Field seperti `customer_name`, `discount`, `temperature_type`,
`expense_type`, `fund`, dan `commission_percent` sudah menjadi bagian skema
aplikasi saat ini. Terapkan migrasi pada database yang benar-benar digunakan
server, bukan hanya pada database lokal atau database pengujian.

### 5.3 Sinkronisasi Online/Offline

- Aplikasi harus bisa berjalan **offline** menggunakan SQLite lokal
- Ketika koneksi tersedia, data SQLite **disinkronkan** ke MySQL server
- Konflik sinkronisasi diselesaikan dengan aturan: data terbaru (timestamp) menang
- Semua endpoint Flask harus mengembalikan response yang kompatibel dengan model data Flutter

### 5.4 Tahapan Implementasi

1. Tinjau kebutuhan fitur dan alur yang sudah ada di Flutter, API, model backend,
   serta migrasi database.
2. Petakan setiap data ke tabel dan field yang sudah tersedia. Catat hanya
   perubahan skema yang benar-benar belum didukung.
3. Jika skema perlu berubah, buat migrasi yang menjaga data lama dan dapat
   diterapkan pada database yang dipakai aplikasi.
4. Selaraskan validasi serta response API dengan model database, kemudian
   hubungkan form dan tampilan Flutter ke endpoint terkait.
5. Uji alur tambah, baca, ubah, dan hapus beserta dampaknya pada laporan,
   stok, hak akses, dan sinkronisasi.
6. Sebelum rilis, periksa log backend dan pastikan migrasi sudah diterapkan pada
   server/database tujuan. Jika penyimpanan menu membalas HTTP 500, gunakan
   log backend untuk membedakan masalah skema, data, dan koneksi database.

---

## Aturan Layout & Tampilan

> Bagian ini **wajib diikuti** di semua halaman dan komponen. Tujuannya adalah tampilan yang rapi, presisi, dan tidak ada elemen yang tumpang tindih atau terpotong di layar manapun.

---

### 6.1 Prinsip Dasar Layout

- **Tidak ada tumpang tindih (overlap):** Setiap widget harus memiliki batas (padding/margin) yang cukup agar tidak bertabrakan dengan widget lain.
- **Auto layout responsif:** Layout harus menyesuaikan ukuran layar secara otomatis — baik di HP Android ukuran kecil (5"), sedang (6"), maupun tablet (8"–10"). Jangan gunakan ukuran piksel hardcoded.
- **Jarak antar elemen konsisten:** Gunakan satuan spacing yang seragam di seluruh aplikasi:
  - Padding dalam card/form: `16px`
  - Jarak antar section/kartu: `12px`
  - Jarak antar form field: `8px`
  - Jarak antar tombol: `8px`

---

### 6.2 Jarak & Pemisah Antar Form / Section

- Setiap **form** (misalnya form Tambah Pengeluaran, form Pindah Dana) harus dibungkus dalam `Card` atau `Container` dengan border/shadow tipis agar terlihat sebagai satu kesatuan.
- Antara satu form dan form berikutnya (atau antara form dan tabel/kartu lainnya), berikan **jarak vertikal minimal 16px**.
- **Jangan satukan** dua form berbeda dalam satu Card — pisahkan secara visual agar tidak membingungkan pengguna.
- Filter/tombol di bagian atas halaman dipisahkan dari konten utama dengan **garis pemisah (Divider)** atau jarak vertikal yang jelas.
- Tombol aksi (Simpan, Batal, Proses, dll) harus selalu berada **di baris paling bawah form**, tidak menyatu dengan field input.

---

### 6.3 Tabel – Tidak Ada Scroll Horizontal

- **Tabel harus tampil penuh dalam lebar layar** tanpa scroll ke kiri/kanan.
- Strategi yang harus diterapkan agar tabel muat di layar:
  1. **Prioritaskan kolom penting** – tampilkan hanya kolom yang paling penting secara default. Kolom yang kurang penting bisa disembunyikan atau ditampilkan via ekspansi row.
  2. **Lebar kolom fleksibel (flex)** – gunakan `flex` atau `Expanded` agar tiap kolom menyesuaikan lebar layar secara proporsional, bukan lebar tetap.
  3. **Kolom teks panjang disingkat** – teks yang melebihi lebar kolom dipotong dengan ellipsis (`...`) dan bisa dilihat lengkap saat row di-tap.
  4. **Kolom Aksi selalu muat** – kolom Aksi (tombol Hapus, Edit, Cetak) diberi lebar tetap yang cukup dan tidak boleh terpotong; jika tombol terlalu banyak, gunakan dropdown menu (icon titik tiga / kebab menu).
  5. **Hindari tabel dengan >6 kolom tampil bersamaan** – jika kolom banyak, pertimbangkan tampilan card-list (tiap baris transaksi jadi card), dengan detail bisa di-expand atau dibuka ke halaman detail.
- **Scroll vertikal diperbolehkan** – tabel boleh panjang ke bawah dan di-scroll secara vertikal.

---

### 6.4 Kartu Ringkasan (Summary Cards)

- Summary cards (Total Transaksi, Total Pendapatan, dll) ditampilkan dalam **grid 2 kolom** agar muat di layar tanpa scroll horizontal.
- Untuk tablet, gunakan **grid 3–4 kolom**.
- Setiap card memiliki padding internal yang seragam dan teks yang tidak terpotong (gunakan `FittedBox` atau `AutoSizeText` jika nilai angka sangat panjang).

---

### 6.5 Filter & Tombol Aksi

- Filter tanggal, dropdown metode pembayaran, dan filter lainnya disusun **secara vertikal** (satu filter per baris) atau **wrap horizontal** (jika layar cukup lebar).
- Tombol aksi besar (Reset, Download, Simpan) selalu memiliki lebar penuh (`width: double.infinity`) agar mudah di-tap di layar sentuh.
- Tombol-tombol kecil yang sejajar (misalnya Batal & Simpan) menggunakan `Row` dengan `Expanded` agar membagi lebar sama rata dan tidak overflow.

---

### 6.6 Typografi & Presisi Visual

- Gunakan ukuran font yang konsisten:
  - Judul halaman: `20–22px`, bold
  - Label section: `14–16px`, semibold
  - Konten/data: `12–14px`, regular
  - Label tabel header: `12px`, bold, warna lebih gelap dari isi
- Angka uang (Rp) selalu diformat dengan pemisah ribuan (contoh: `Rp 125.000`).
- Tanggal/jam ditampilkan dalam format Indonesia: `DD MMM YYYY` dan `HH:mm`.
- Warna teks harus kontras dengan background — hindari teks abu-abu muda di background putih.

---

## Catatan untuk Implementasi

1. **Navigasi Kelola:** Gunakan pola nested navigation atau named routes sehingga setiap sub-halaman Kelola bisa diakses mandiri tapi navbar Kelola tetap terlihat.
2. **Filter Tanggal:** Gunakan komponen date picker yang mendukung pilihan hari tunggal, rentang tanggal (minggu), dan bulan.
3. **Grafik:** Gunakan library Flutter yang sudah ada di proyek (seperti `fl_chart`) untuk Bar Chart dan Pie Chart.
4. **QR Code:** Gunakan library QR generator Flutter dan pastikan bisa disimpan ke galeri perangkat.
5. **Cetak Struk:** Pastikan struk yang dicetak ulang memuat semua field terbaru (Nama Pelanggan, Tipe Suhu, Diskon, dll).
6. **Kirim ke WA:** Gunakan deep link WhatsApp (`wa.me`) dengan pesan yang berisi ringkasan transaksi.
7. **Akses Role:** Semua pembatasan akses harus dicek di sisi Flutter (UI) dan sisi backend (API).
8. **State Management:** Konsisten menggunakan Riverpod (sudah digunakan di proyek).
9. **Layout:** Ikuti semua aturan layout di Bagian 6 — tidak ada tumpang tindih, tidak ada scroll horizontal pada tabel, semua elemen muat di layar.

---

*Dokumen ini dibuat berdasarkan PRD v3.0 dan diskusi pengembangan fitur POS Jou Coffee.*
*Branch: `edit_frontend` | Dibuat: November 2026*
