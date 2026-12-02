# PRD – POS Jou Coffee

Versi 3.0 · 30 November 2026 · Pembaruan fitur dan database dari v2.0 · Platform: Android (HP dan tablet) · Status: Siap dikerjakan tim implementasi

## 0. Cara Memakai Dokumen Ini

Dokumen ini ditujukan bagi programmer atau model AI yang mengimplementasikan aplikasi.

- Dokumen bersifat **high level**: menjelaskan apa yang dibangun, urutannya, dan aturan yang tidak boleh dilanggar. Detail teknis (nama kolom database, daftar endpoint lengkap, gaya visual) diputuskan implementer selama tidak melanggar dokumen ini.
- **Nama halaman, kartu, kolom tabel, dan tombol** yang ditulis dalam tanda kutip atau huruf tebal di Bagian 9 adalah teks tampilan final. Pakai persis seperti tertulis.
- Kerjakan **fase secara berurutan** (Bagian 9). Jangan mulai fase berikutnya sebelum bagian "Selesai bila" pada fase sebelumnya terpenuhi.
- Prioritas: tanpa tanda = **P0** (wajib untuk rilis pertama). Bertanda **(P1)** = penting, dikerjakan setelah semua P0 di fase tersebut selesai.
- Aturan bisnis di Bagian 5, 8, dan 10 tidak boleh diubah atau ditebak sendiri. Bila ada hal yang belum jelas, pakai asumsi default di Bagian 13 dan catat keputusannya.
- Bila skema database v2 sudah pernah dibuat, buat migrasi (Alembic untuk MySQL dan Drift untuk SQLite) menuju skema di Bagian 11. Data lama tidak boleh hilang tanpa persetujuan pemilik produk.

## 1. Ringkasan Perubahan dari v2.0

**Ditambah atau diubah:**

| Area | Perubahan |
| --- | --- |
| POS | Setiap transaksi punya **Nama Pelanggan**. Menu bertipe suhu (Hot/Iced). Tampilan dan fitur POS disesuaikan dengan Menu, Resep, Stok, Channel, dan Laporan |
| Laporan | Menjadi 4 halaman: **Laporan Penjualan** (halaman utama), **Laporan Pengeluaran**, **Summary Kas**, **Summary Penjualan**. Bisa diakses semua role, Kasir hanya melihat |
| Kelola | Setiap fitur punya halamannya sendiri, navbar tetap di Kelola. Fitur: Manajemen Menu, Manajemen Bahan Baku, Manajemen Resep, Manajemen Stok, Meja dan QR, Manajemen Channel, Manajemen Akun |
| Harga dan HPP | Tipe Suhu per menu, resep per suhu, HPP otomatis, dan **Setting Harga Jual** (markup dan pembulatan) |
| Keuangan | Sumber Dana (Cash dan QRIS), Pindah Dana, Tambah Dana, Fee Channel, HPP Efektif |
| Akun | Manajemen Akun (hanya Superadmin) dengan role yang bisa ditambah dan hak akses yang dipilih Superadmin |
| Database | Skema diperbarui (Bagian 11) |

**Dihapus atau digantikan** (tidak ada di spesifikasi baru, mohon konfirmasi di Bagian 13):

| Fitur v2 | Pengganti |
| --- | --- |
| Shift kas (buka/tutup shift, modal awal, selisih laci) | Summary Kas berbasis Sumber Dana |
| Pengeluaran oleh Kasir, kategori pengeluaran dinamis, foto nota | Laporan Pengeluaran dengan Tipe Pengeluaran (Umum/lainnya, Bahan Baku); hanya Admin/Superadmin yang menambah |
| Varian dan modifier menu, foto menu | Tipe Suhu per menu dan resep per suhu |
| Harga per channel | Channel hanya punya Komisi (%); harga online = harga menu |
| Satuan sebagai fitur sendiri, stok masuk/penyesuaian/waste/opname | Manajemen Stok (Tambah Stok, Reset Stok) dengan satuan tetap: gram, ml, pcs, Paket |
| Void/refund di POS | Aksi Hapus dan Edit oleh Admin di Laporan Penjualan |
| Halaman Perangkat (batas dan cabut perangkat), Pengaturan Sistem, Audit Log, Konfigurasi | Dihapus dari Kelola. Nilai pengaturan menjadi konstanta di server (Bagian 13) |
| Batas 1 akun Kasir | Akun tidak dibatasi jumlahnya |
| Ekspor PDF/Excel di semua laporan | Hanya Download PDF/CSV di Summary Kas |
| Laporan per channel, grafik per jam dan per channel | Grafik di Summary Penjualan sesuai spesifikasi baru |

## 2. Ringkasan Produk dan Tujuan

Jou Coffee POS adalah aplikasi kasir mobile untuk **satu outlet**. Aplikasi tetap bisa dipakai saat internet mati (offline-first) dan otomatis sinkron ke server saat online. Aplikasi mencakup POS kasir, pesanan online (GoFood dkk., input manual), QR menu untuk pelanggan, laporan penjualan dan keuangan, serta pengelolaan menu, bahan baku, resep, dan stok.

**Masalah yang diselesaikan:**

- Transaksi tidak boleh berhenti saat internet putus.
- Pesanan GoFood/GrabFood/ShopeeFood dicatat terpisah dari kas dan laporan.
- Pelanggan antre di kasir hanya untuk memesan.
- Stok bahan baku tidak terpotong otomatis sehingga selisih dan HPP sulit dilacak.
- Owner butuh laporan laba yang jelas dan batas hak akses yang bisa diatur.

**Metrik keberhasilan:**

| Tujuan | Target |
| --- | --- |
| Transaksi offline tersimpan sukses | 100% |
| Waktu dari tap Bayar sampai tersimpan lokal | < 1 detik |
| Transaksi hilang atau duplikat setelah sync | 0 |
| Porsi pesanan dine in lewat QR menu | ≥ 30% setelah 3 bulan |
| Median waktu approval pesanan QR oleh kasir | < 1 menit |
| Selisih stok sistem vs hitung fisik | < 5% |

## 3. Ruang Lingkup

**Masuk lingkup (versi ini):**

- Aplikasi kasir **Android: HP dan tablet** (portrait dan landscape), online dan offline.
- Tipe pesanan Dine In, Take Away, dan Delivery (Delivery hanya lewat channel seperti GoFood, diinput manual).
- QR menu untuk pelanggan (web ringan), dengan pembayaran tunai (approval kasir) dan QRIS dinamis.
- Laporan: Laporan Penjualan, Laporan Pengeluaran, Summary Kas, Summary Penjualan.
- Kelola: Menu, Bahan Baku, Resep, Stok, Meja dan QR, Channel, Akun.

**Di luar lingkup:** iOS, multi-outlet, integrasi API resmi GoFood/GrabFood/ShopeeFood, member dan voucher, integrasi akuntansi (lihat Bagian 15).

## 4. Teknologi dan Arsitektur

Alur umum: aplikasi Flutter menulis ke SQLite lokal, lalu worker sinkronisasi mengirim ke Flask REST API yang menyimpan ke MySQL. Notifikasi realtime lewat WebSocket dan FCM. QR menu adalah web ringan yang memakai API publik yang sama.

| Lapisan | Teknologi |
| --- | --- |
| Aplikasi | Flutter (Android HP dan tablet), Riverpod, go_router |
| Database lokal (offline) | SQLite via Drift |
| Jaringan dan sync | Dio, connectivity_plus, WorkManager (sync latar belakang Android) |
| Printer | Thermal Bluetooth ESC/POS 58/80 mm |
| Backend | Flask, SQLAlchemy, Alembic, Flask-JWT-Extended, Flask-SocketIO |
| Server | Gunicorn, Nginx, Redis (pub/sub realtime dan rate limit) |
| Database server | MySQL 8 |
| Notifikasi | FCM (push) dan WebSocket (saat aplikasi aktif) |
| QR menu | Web ringan (PWA), tanpa instal dan tanpa login |
| Pembayaran | Payment gateway dengan QRIS dinamis (provider belum dipilih) |

## 5. Aturan Utama (Wajib Dipatuhi di Semua Fase)

1. **Offline-first.** Semua aksi kasir menulis ke SQLite lebih dulu. Layar tidak pernah menunggu server. Sinkronisasi berjalan di latar belakang.
2. **ID dari perangkat.** Semua data memakai UUID yang dibuat di perangkat agar tidak bentrok saat offline. Nomor invoice berformat kode perangkat, tanggal, urut (contoh: `JOU-K01-20261102-0007`). Kode perangkat diberikan otomatis saat login pertama.
3. **Sync idempoten.** Mengirim ulang data yang sama tidak boleh membuat duplikat. Tidak ada transaksi hilang atau ganda.
4. **Tidak ada hapus fisik.** Transaksi dan master data memakai soft delete. Aksi **Hapus**, **Edit**, dan **Reset** selalu lewat konfirmasi (Reset ditambah PIN Admin), dicatat sebagai jejak audit (siapa, kapan, nilai sebelum dan sesudah), dan dampaknya ke stok, kas, dan laporan dikoreksi otomatis. Data hasil Hapus/Reset tidak ikut laporan.
5. **Aturan konflik.** Master data: server menang. Dua perangkat memproses pesanan QR yang sama: yang pertama masuk ke server menang, perangkat lain diberi tahu.
6. **Stok berbasis pergerakan.** Isi Awal, Isi Masuk, dan Isi Keluar berasal dari pergerakan stok. Sisa = Isi Awal + Isi Masuk − Isi Keluar, dihitung server. Stok boleh minus dan ditandai untuk audit.
7. **Hak akses di server.** Izin divalidasi di server (RBAC lewat JWT). Menyembunyikan menu di aplikasi saja tidak cukup. Saat offline, izin dibaca dari cache lokal.
8. **Format data.** Uang memakai tipe desimal (bukan float). Waktu disimpan UTC dan ditampilkan WIB. Format Rupiah. Harga menu adalah harga akhir: **tanpa PPN dan service charge**.
9. **Data historis dibekukan.** Setiap item transaksi menyimpan harga, diskon, tipe suhu, dan **HPP saat transaksi**. Perubahan harga atau resep tidak mengubah laporan lama.
10. **Suhu menentukan resep.** Setiap item transaksi punya Tipe Suhu terpilih (Hot atau Iced). Resep bertipe Umum ditambah resep sesuai suhu menentukan HPP, pemotongan stok, dan ketersediaan menu.
11. **Pembayaran QR dipercaya dari server saja.** Total pesanan QR dihitung server. Status lunas QRIS hanya berubah dari webhook gateway yang terverifikasi, tidak pernah dari browser pelanggan.
12. **Aksi sensitif.** Diskon di atas batas butuh PIN Admin (batas tetap di server, usulan awal 20%). Konfirmasi QRIS statis oleh kasir dan aksi Hapus/Edit/Reset dicatat di jejak audit.
13. **Waktu otomatis.** Pada form yang punya "Tanggal", tanggal dipilih pengguna dan **jam otomatis dari jam perangkat** saat data disimpan. Server juga mencatat waktu terima.
14. **Master data yang sudah dipakai tidak dihapus permanen.** Menu atau bahan yang sudah punya transaksi atau resep hanya dinonaktifkan, riwayat tetap utuh. Akun yang dihapus tetap tercatat namanya di riwayat transaksi.
15. **UX.** Bahasa Indonesia, tombol besar, konfirmasi untuk aksi kritis. Aksi pada tabel CRUD adalah **Edit** dan **Hapus**, kecuali disebut lain. Di HP tabel boleh scroll horizontal atau tampil sebagai kartu.

## 6. Peran dan Hak Akses

Role bawaan: **Kasir**, **Admin/Owner**, dan **Super Admin**. Superadmin bisa menambah role baru dan memilih **Hak Akses** per akun di Manajemen Akun. Tabel berikut adalah **default** tiap role.

| Area | Kasir | Admin/Owner | Super Admin |
| --- | --- | --- | --- |
| POS dan approval pesanan QR | ✔ | ✔ | ✔ |
| Laporan Penjualan: lihat, Cetak Ulang, Kirim Ke WA | ✔ | ✔ | ✔ |
| Laporan Penjualan: Hapus, Edit, Reset Penjualan | ✖ | ✔ | ✔ |
| Laporan Pengeluaran: lihat | ✔ | ✔ | ✔ |
| Laporan Pengeluaran: Tambah, Edit, Hapus, Reset Pengeluaran | ✖ | ✔ | ✔ |
| Summary Kas: lihat dan Download PDF/CSV | ✔ | ✔ | ✔ |
| Summary Kas: Pindah Dana dan Tambah Dana | ✖ | ✔ | ✔ |
| Summary Penjualan: lihat | ✔ | ✔ | ✔ |
| Kelola: Menu, Bahan Baku, Resep, Stok, Meja dan QR, Channel | ✖ | ✔ | ✔ |
| Kelola: Manajemen Akun | ✖ | ✖ | ✔ |

**Catatan:**

- Super Admin dibuat saat instalasi (seed) dan tidak bisa dihapus.
- Kasir hanya melihat di semua halaman Laporan. Kasir juga melihat label "Stok habis" di POS, tetapi tidak membuka Kelola.
- Sesuai spesifikasi, halaman Laporan terbuka untuk semua role, jadi Kasir ikut melihat HPP dan laba di Summary Kas (lihat Bagian 13).

## 7. Struktur Aplikasi dan Navigasi

Navigasi utama berupa bottom navigation di HP dan navigation rail di tablet:

- **POS**: layar transaksi kasir.
- **Pesanan**: Inbox QR (menunggu approval) dan status pesanan online yang sedang berjalan.
- **Laporan**: empat halaman dalam tab: **Laporan Penjualan** (halaman utama dan tab pertama), **Laporan Pengeluaran**, **Summary Kas**, **Summary Penjualan**. Terbuka untuk semua role.
- **Kelola** (Admin dan Superadmin): halaman daftar fitur. Klik salah satu fitur membuka **halaman fitur itu sendiri** (1 fitur 1 halaman), dan **navbar tetap berada di Kelola**. Fitur: Manajemen Menu, Manajemen Bahan Baku, Manajemen Resep, Manajemen Stok, Meja dan QR, Manajemen Channel, Manajemen Akun (hanya Superadmin).
- **Akun**: profil dan keluar.

## 8. Referensi Bersama: Filter Periode dan Definisi Metrik

### 8.1 Filter Periode (dipakai di keempat halaman Laporan)

- **Mode:** Hari, Minggu, atau Bulan (default Hari ini).
- **Pilih tanggal:** mode Hari memakai tanggal itu. Mode Minggu: pilih tanggal mana pun dalam minggu yang ingin dilihat, sistem memakai minggu (Senin sampai Minggu) yang memuat tanggal itu. Mode Bulan: sistem memakai bulan yang memuat tanggal itu.
- **Jam:** pilih rentang jam (dari jam, sampai jam), default seluruh hari. Rentang jam berlaku pada setiap hari dalam periode.
- Zona waktu WIB.

### 8.2 Definisi Metrik

Semua metrik hanya menghitung transaksi yang tidak dihapus dan berstatus APPROVED ke atas (Bagian 10), sesuai Filter Periode.

| Metrik | Rumus |
| --- | --- |
| Total Transaksi | Jumlah invoice |
| Total Item | Jumlah qty semua item |
| Total Pendapatan / Total Penjualan | Jumlah total setelah diskon |
| Rata-rata Transaksi | Total Pendapatan ÷ Total Transaksi |
| Rata-rata/Hari | Total Pendapatan ÷ jumlah hari dalam periode |
| Penjualan Hot / Iced | Total Rp dan jumlah item dari item bersuhu Hot atau Iced |
| Total Cash / Total QRIS | Total penjualan menurut metode bayar |
| Total HPP | Jumlah (HPP saat transaksi × qty) semua item terjual |
| Total Fee Channel | Jumlah (Komisi % channel × total pesanan) untuk pesanan channel |
| HPP Efektif | Total HPP + Total Fee Channel |
| Laba Kotor | Total Penjualan − Total HPP |
| Total Pengeluaran | Semua pengeluaran (Umum/lainnya dan Bahan Baku) |
| Laba Bersih | Laba Kotor − Total Fee Channel − pengeluaran bertipe Umum/lainnya |
| Margin menu | Harga Jual − HPP. Margin % = Margin ÷ Harga Jual |
| Saldo Akhir (per sumber dana) | Tambah Dana + Penjualan + Pindah Dana masuk − Belanja − Pindah Dana keluar, kumulatif sampai akhir periode |
| Total Saldo Keseluruhan | Jumlah Saldo Akhir semua sumber dana |
| Top 10 Menu | Peringkat berdasarkan qty terjual |
| Top 10 Pelanggan | Peringkat berdasarkan total belanja. Nama dikelompokkan tanpa membedakan huruf besar/kecil dan spasi di tepi |

Pengeluaran bertipe Bahan Baku tidak dikurangkan lagi dari Laba Bersih karena biaya bahan sudah masuk HPP (mencegah hitungan ganda).

## 9. Alur Pengerjaan (Fase)

| Fase | Nama | Hasil utama | Bergantung pada |
| --- | --- | --- | --- |
| 0 | Fondasi | Repo, CI, ERD, konvensi API, kerangka aplikasi | – |
| 1 | Autentikasi, Role, Manajemen Akun | Login, role, hak akses, Manajemen Akun | 0 |
| 2 | Kelola: Menu, Channel, Meja dan QR | Halaman Kelola dan tiga fitur CRUD pertama | 1 |
| 3 | Sinkronisasi | Sync engine dua arah dan indikator status | 2 |
| 4 | POS Kasir | Transaksi offline/online dengan Nama Pelanggan dan suhu | 3 |
| 5 | Kelola: Bahan Baku, Resep, Stok, Harga | HPP otomatis, stok terpotong, Setting Harga Jual | 4 |
| 6 | Pesanan Online, Laporan Penjualan, Summary Penjualan | Delivery manual, dua halaman laporan penjualan | 4, 5 |
| 7 | Laporan Pengeluaran dan Summary Kas | Pengeluaran, Sumber Dana, laba | 5, 6 |
| 8 | QR Menu (Tunai) dan Notifikasi | QR meja, web menu, approval kasir | 3, 4, 5 |
| 9 | QRIS Dinamis | Pembayaran QRIS otomatis via gateway | 8 |
| 10 | Kesiapan Produksi | Uji lapangan, keamanan, backup, UAT, rilis | Semua |

Urutan adalah panduan pengerjaan, bukan estimasi jadwal.

### Fase 0 – Fondasi

**Tujuan:** menyiapkan dasar proyek agar fase berikutnya berjalan tanpa bongkar ulang.

- Siapkan repo untuk aplikasi Flutter dan API Flask, CI sederhana (lint dan test), serta lingkungan dev dan staging.
- Finalkan wireframe layar utama: POS, empat halaman Laporan, halaman Kelola, dan Inbox QR. Layout HP dan tablet (POS dua panel di landscape).
- Finalkan ERD sesuai Bagian 11. Tabel yang disinkronkan punya kolom standar: id (UUID), created_at, updated_at, deleted_at, created_by, device_id, server_version (diisi server).
- Siapkan migrasi berversi untuk MySQL (Alembic) dan SQLite (Drift).
- Tetapkan konvensi API: prefiks `/api/v1`, JWT untuk semua endpoint non-publik, format error seragam, dan spesifikasi OpenAPI.
- Siapkan kerangka Flutter: state management, routing, lapisan data lokal, lapisan jaringan.

**Selesai bila:** CI berjalan, ERD dan OpenAPI awal disetujui, dan aplikasi kosong bisa dibuild ke HP dan tablet Android serta terhubung ke API.

### Fase 1 – Autentikasi, Role, dan Manajemen Akun

**Tujuan:** setiap pengguna masuk dengan role dan hak akses yang benar.

- Login username dan password. Semua akun juga punya **PIN 6 digit** untuk masuk cepat. Access token berumur pendek (15 menit) plus refresh token.
- Role: Kasir, Admin/Owner, dan role tambahan yang dibuat Superadmin. Super Admin dibuat lewat seed.
- **Manajemen Akun (CRUD), hanya Superadmin:**
  - Form **Tambah Akun**: Nama, Username, Password, PIN 6 digit, Role (bisa tambah role baru, pilihan bawaan Kasir dan Admin/Owner), Hak Akses (dipilih Superadmin per akun agar pembagian tugas tidak tumpang tindih).
  - Tabel: Nama, Username, Status (Aktif/Nonaktif), Aksi (Edit dan Hapus Akun).
  - Hak Akses berlaku per halaman dan per aksi (lihat, tambah, ubah, hapus), dengan nilai awal mengikuti role.
- Perangkat terdaftar otomatis saat login pertama (untuk kode perangkat dan sync), tanpa batas jumlah dan tanpa halaman pengelolaan.
- Login offline: password/PIN di-hash lokal. Sesi offline maksimal 7 hari, setelah itu wajib online.
- Akun yang dinonaktifkan atau dihapus tidak bisa login maupun sync. Penghapusan akun adalah soft delete.
- Navigasi menyesuaikan hak akses (Bagian 7). Menu tanpa izin disembunyikan dan server menolak aksesnya.

**Selesai bila:** Superadmin bisa membuat akun dengan hak akses terbatas, Kasir tidak melihat Kelola, server menolak akses tanpa izin, akun nonaktif atau terhapus tidak bisa login atau sync, dan sesi offline lebih dari 7 hari ditolak.

### Fase 2 – Kelola: Manajemen Menu, Manajemen Channel, Meja dan QR

**Tujuan:** Admin menyiapkan menu, channel, dan meja. Halaman Kelola dibangun di fase ini sesuai Bagian 7.

**Manajemen Menu (CRUD)** (harga jual manual dulu, HPP dan harga otomatis menyusul di Fase 5):

- Form **Tambah Menu**:
  - Id Menu (unik, default otomatis seperti M001 dan boleh diubah)
  - Kategori: pilih dari kategori yang sudah pernah dibuat atau tambah kategori baru langsung dari form
  - Nama Menu
  - Tipe Suhu, tiga pilihan: **Pilihan** (kasir atau pelanggan memilih Hot/Iced saat memesan), **Hot Only** (hanya panas), **Iced Only** (hanya dingin)
  - Harga Jual (diinput manual)
- Kartu ringkasan: **Total Menu**, **Setting Aktif**, **Dengan HPP Valid**.
- Tabel: ID, Kategori, Nama, Tipe Suhu, HPP, Harga Jual, Margin, Aksi.

**Manajemen Channel (CRUD):**

- Form **Tambah Channel**: Nama Channel, Kode Channel, Komisi (%), tombol Batal dan Simpan.
- Tabel: Nama Channel, Kode Channel, Komisi (%), Aksi.

**Meja dan QR (CRUD):**

- Form **Tambah Meja**: No Meja, Nama Meja, tombol Batal dan Simpan.
- Tabel: No Meja, Nama Meja, Gambar QR, Aksi. Klik Gambar QR menampilkan pilihan **simpan** atau **download**.
- QR berisi tautan QR menu dengan token bertanda tangan per meja (halaman web QR menu dibangun di Fase 8).

**Selesai bila:** Admin membuat menu, channel, dan meja; semuanya tersimpan di server dan terbaca oleh akun Kasir; QR meja bisa disimpan dan diunduh.

### Fase 3 – Sinkronisasi Offline dan Online

**Tujuan:** membangun mesin sync sekali dan dipakai oleh semua fitur berikutnya.

- Aplikasi memakai antrean perubahan lokal (`sync_outbox`) dan worker latar belakang. Pemicu sync: aplikasi dibuka, koneksi kembali, setelah transaksi, tombol manual, dan terjadwal (WorkManager di Android).
- Backend menyediakan **push** (kirim batch, duplikat ditolak lewat idempotency key) dan **pull** (ambil perubahan sejak `server_version` terakhir).
- Retry dengan exponential backoff.
- Indikator status di UI: Online / Offline / Menyinkronkan / N data menunggu.
- Server mencatat waktu terima. Selisih jam perangkat lebih dari 5 menit ditandai.
- Retensi lokal: transaksi 90 hari terakhir. Data lebih lama hanya di server.
- Master data (menu, kategori, channel, meja, dan nantinya resep serta stok) di-pull ke SQLite agar tersedia saat offline.

**Selesai bila:** menu dari Fase 2 muncul di perangkat baru lalu tetap bisa dibuka saat internet mati, data uji yang dikirim berulang tidak membuat duplikat, dan indikator sync akurat.

### Fase 4 – POS Kasir (Offline dan Online)

**Tujuan:** kasir bisa berjualan penuh, termasuk tanpa internet.

- Layout HP: katalog satu kolom dengan keranjang sebagai panel bawah. Layout tablet: dua panel (katalog kiri, keranjang kanan).
- **Nama Pelanggan** wajib diisi pada setiap transaksi sebelum bayar. Tampil di keranjang, struk, dan data transaksi.
- Katalog per kategori (dari Manajemen Menu), pencarian, dan favorit (P1).
- **Pilih suhu:** menu bertipe Pilihan meminta kasir memilih Hot atau Iced saat masuk keranjang. Hot Only dan Iced Only otomatis. Menu yang sama dengan suhu berbeda menjadi baris keranjang terpisah.
- Tipe pesanan: Dine In (pilih meja dari Meja dan QR) dan Take Away. Delivery ditambahkan di Fase 6.
- Keranjang: ubah qty, catatan item, diskon manual per item atau per transaksi (nominal atau persen). Diskon di atas batas butuh PIN Admin.
- Metode bayar: **Cash** (hitung kembalian) dan **QRIS statis** (kasir mengonfirmasi uang masuk, tetap jalan offline, tercatat di jejak audit).
- Simpan (hold) pesanan dan lanjutkan nanti (P1).
- Cetak struk dan tiket dapur/bar lewat printer Bluetooth, serta Cetak Ulang. Struk memuat invoice, tanggal dan waktu, Nama Pelanggan, tipe pesanan atau meja, item beserta suhunya, diskon, total, dan metode. Siapkan fallback bagikan PDF.
- Pesanan POS langsung berstatus APPROVED (Bagian 10).
- Semua fitur P0 di fase ini berjalan 100% offline.
- Pembatalan atau koreksi transaksi dilakukan Admin lewat Aksi Hapus atau Edit di Laporan Penjualan (Fase 6).

**Keterkaitan POS dengan modul lain** (agar tampilan dan fitur POS konsisten):

| Bagian POS | Sumber data atau tujuan |
| --- | --- |
| Daftar menu, kategori, harga | Manajemen Menu (Harga Jual) |
| Pilihan Hot/Iced | Tipe Suhu menu |
| Label "Stok habis", pemotongan stok | Manajemen Stok dan Manajemen Resep (Fase 5) |
| Pilihan meja | Meja dan QR |
| Pesanan Delivery dan Fee Channel | Manajemen Channel (Fase 6) |
| Metode Cash dan QRIS | Sumber Dana dan Kas Per Metode di Summary Kas (Fase 7) |
| Setiap transaksi | Tabel di Laporan Penjualan dan Top 10 Pelanggan di Summary Penjualan (Fase 6) |

**Selesai bila:** serangkaian transaksi uji tanpa internet tersimpan semua (< 1 detik per transaksi), setiap transaksi punya Nama Pelanggan dan suhu, struk tercetak di 2–3 merek printer umum, dan setelah online semuanya terkirim tanpa duplikat.

### Fase 5 – Kelola: Manajemen Bahan Baku, Resep, Stok, dan Setting Harga

**Tujuan:** HPP dihitung otomatis, stok terpotong otomatis, dan menu yang bahannya habis tidak bisa dijual.

**Manajemen Bahan Baku (CRUD):**

- Form **Tambah Bahan Baku**:
  - Nama Bahan Baku: bisa ditambah saat pertama kali, selanjutnya dipilih dari daftar
  - Nama Kemasan (diinput manual, contoh: Sachet 1kg, Botol 500ml)
  - Isi Kemasan (angka bulat, contoh 1000)
  - Satuan Isi: pilihan gram, ml, pcs, **Paket** (bentuk jasa)
  - Harga Kemasan (Rp)
  - Harga Satuan (Rp), **otomatis** = Harga Kemasan ÷ Isi Kemasan, ditampilkan di form
  - Tombol Batal dan Simpan
- Tombol **Push Semua ke Stok**: memasukkan semua bahan yang belum dipush ke Manajemen Stok.
- Kartu ringkasan: **Total Jenis**, **Total Nilai Kemasan**, **Sudah DiPush**.
- Tabel: Nama Bahan, Nama Kemasan, Isi Kemasan, Satuan Isi, Harga Kemasan, Harga Satuan, Status (sudah atau belum dipush), Aksi.

**Manajemen Resep (CRUD):**

- Form **Tambah Resep**:
  - Menu (dari Manajemen Menu)
  - Bahan (dari Manajemen Bahan Baku)
  - Isi Bahan Baku (angka bulat)
  - Satuan (otomatis dari Bahan Baku)
  - Tipe, tiga pilihan: **Umum** (berlaku untuk Hot dan Iced), **Hot Only** (panas saja), **Iced Only** (dingin saja)
- Filter: **Semua Menu**, **Semua Bahan**, **Semua Tipe** (masing-masing berisi pilihan yang ada).
- Tabel: Id Menu, Nama Menu, Bahan, Isi, Satuan, Tipe, Aksi.
- Validasi: menu Hot Only tidak boleh punya resep Iced Only, dan sebaliknya.

**Manajemen Stok:**

- Form **Tambah Stok**: Nama Bahan (dipilih dari Nama Bahan Baku), Nama Kemasan, Isi Kemasan, Satuan Isi, Harga Kemasan, Harga Satuan (otomatis, rumus sama seperti Bahan Baku), tombol Batal dan Simpan. Setiap simpan menambah **Isi Masuk** sebesar Isi Kemasan.
- Tombol **Reset Stok** (Admin/Superadmin, dengan konfirmasi dan PIN Admin).
- Tabel: Bahan, Satuan, Isi Awal, Isi Masuk, Isi Keluar, Sisa, Harga Satuan, Aksi.
- **Stok habis:** bila stok salah satu bahan resep habis, menu terkait tidak bisa ditambahkan ke keranjang dan menampilkan label **Stok habis**. Klik label menampilkan daftar menu yang habis (beserta bahan penyebabnya). Ketersediaan dihitung per suhu: menu bertipe Pilihan yang bahan Iced-nya habis tetap bisa dijual Hot.
- **Stok menipis:** saat Sisa tinggal 20% atau kurang, sistem menampilkan pesan berisi sisa stok bahan tersebut kepada Admin dan Superadmin.
- Pemotongan stok: saat transaksi berstatus APPROVED, Isi Keluar bertambah sesuai resep Umum ditambah resep suhu terpilih, dikali qty. Hapus atau Edit transaksi mengoreksi stok.

**HPP dan Setting Harga Jual (di Manajemen Menu):**

- HPP menu = jumlah (Isi Bahan × Harga Satuan terbaru) untuk resep Umum ditambah resep sesuai suhu. Menu "Pilihan" punya HPP Hot dan HPP Iced, tabel menampilkan keduanya.
- Form **Setting Harga Jual**:
  - **Mode Perhitungan Harga**: tombol ON/OFF. ON berarti harga otomatis = HPP + Markup%. OFF berarti Harga Jual manual.
  - **Persentase Markup (%)**: tampilkan contoh. Misalnya HPP Rp 6.200 dengan markup 100% menjadi Rp 12.400, lalu dibulatkan ke Rp 500 menjadi Rp 12.500.
  - **Pembulatan (Rp)**: pilihan Otomatis (ke bulatan terdekat), atau kelipatan Rp 100, 500, 1.000, 5.000, 10.000.
  - Tampilan **preview perhitungan** sebelum disimpan.
  - Tombol **Batal**, **Simpan Setingan**, dan **Hitung Ulang Semua** (menghitung ulang harga semua menu).
- Kartu "Setting Aktif" menampilkan mode, markup, dan pembulatan yang sedang dipakai. Kartu "Dengan HPP Valid" menghitung menu yang HPP-nya bisa dihitung penuh (resep lengkap dan harga satuan terisi).
- Margin di tabel menu dihitung sesuai Bagian 8.2.

**Selesai bila:** menjual menu mengurangi bahan sesuai resep dan suhu, menu dengan bahan habis tampil "Stok habis" per suhu, pesan stok 20% muncul, HPP dan margin muncul di Manajemen Menu, Hitung Ulang Semua mengubah harga sesuai setelan, dan dua perangkat offline yang menjual bahan yang sama tidak saling menimpa saat sync.

### Fase 6 – Pesanan Online, Laporan Penjualan, dan Summary Penjualan

**Tujuan:** semua penjualan, termasuk GoFood dkk., masuk laporan penjualan yang lengkap.

**Pesanan Online (Delivery) di POS:**

- Tipe Delivery: pilih Channel (dari Manajemen Channel), isi ID pesanan eksternal dan Nama Pelanggan, pilih item dan suhu. Harga memakai harga menu.
- Fee Channel = Komisi (%) channel × total pesanan, dicatat per transaksi.
- Metode bayar pesanan online dicatat sebagai QRIS (Bagian 13).
- Status pesanan online: Diterima, Diproses, Siap, Diambil driver (P1).

**Halaman Laporan dan "Laporan Penjualan" (halaman utama):**

- Terbuka untuk semua role. Kasir hanya melihat, Cetak Ulang, dan Kirim Ke WA.
- Filter: **Filter Periode** (Bagian 8.1), **Metode Pembayaran** (Cash, QRIS), **Tipe Suhu** (Hot, Iced). Tombol **Reset Penjualan** (Admin/Superadmin) menghapus lunak semua transaksi pada filter aktif dengan konfirmasi dan PIN Admin.
- Kartu: **Total Transaksi**, **Total Pendapatan**, **Rata-rata/Hari**, **Penjualan Hot**, **Penjualan Iced**.
- Bagian **Per Metode**: **Total Cash** dan **Total Qris**.
- Tabel (satu baris per item transaksi): Tanggal, Waktu, Invoice, Menu, Qty, Harga, Total, Diskon, Tipe Suhu, Metode, Aksi.
- Aksi: **Hapus** (Admin/Superadmin), **Cetak Ulang**, **Kirim Ke WA**, **Edit** (Admin/Superadmin). Aksi bekerja pada tingkat invoice. Edit bisa mengubah item, qty, diskon, metode, tipe suhu, dan Nama Pelanggan; stok, kas, dan laporan dihitung ulang otomatis dan tercatat di jejak audit.
- Kirim Ke WA membuka WhatsApp di perangkat dengan isi struk (lewat fitur share atau tautan WhatsApp, tanpa API WhatsApp). Nomor tujuan dipilih atau diisi saat mengirim.
- Laporan bisa dibuka offline dari data lokal 90 hari (P1).

**"Summary Penjualan":**

- Filter Periode (Bagian 8.1).
- Kartu: **Total Transaksi**, **Total Item**, **Total Pendapatan**, **Rata-rata Transaksi**, **Rata-rata/Hari**, **Total Penjualan Hot**, **Total Penjualan Iced**.
- **Grafik Penjualan**: sumbu x = menu, sumbu y = Rp dengan kelipatan Rp 10.000, atau disesuaikan otomatis agar maksimal 10 tingkatan.
- **Perbandingan Hot VS Iced** dalam grafik lingkaran.
- **Top 10 Menu** dan **Top 10 Pelanggan** (definisi di Bagian 8.2).

**Selesai bila:** angka kedua halaman cocok dengan transaksi uji POS dan online, Hapus/Edit/Reset memperbarui stok dan angka laporan, Kasir tidak melihat tombol Hapus, Edit, dan Reset, serta Nama Pelanggan muncul di struk dan Top 10 Pelanggan.

### Fase 7 – Laporan Pengeluaran dan Summary Kas

**Tujuan:** biaya, saldo per sumber dana, dan laba tercatat jelas.

**"Laporan Pengeluaran"** (semua role melihat; tambah, edit, hapus, dan reset hanya Admin/Superadmin):

- **Tipe Pengeluaran**, dua pilihan: **Umum/lainnya** dan **Bahan Baku**. Berfungsi sebagai filter tabel (kosong berarti semua) dan sebagai isian wajib saat menambah pengeluaran.
- **Filter Periode** (Bagian 8.1). Tombol **Reset Pengeluaran** (Admin/Superadmin, konfirmasi dan PIN Admin).
- Form **Tambah Pengeluaran**: Tanggal (jam otomatis dari perangkat), Nama, Jumlah (Rp), Keterangan, Sumber Dana (Cash atau QRIS), tombol Batal dan Simpan.
- Kartu **Total Pengeluaran** (mengikuti filter).
- Tabel: Tanggal, Waktu, Nama, Username (akun yang sedang login di perangkat, otomatis), Keterangan, Sumber, Aksi.

**"Summary Kas"** (semua role melihat dan mengunduh; form hanya Admin/Superadmin):

- **Filter Periode** dan tombol **Download PDF/CSV**.
- Kartu: **Total Penjualan**, **Total HPP**, **Laba Kotor**, **Total Pengeluaran**, **Laba Bersih**, **Total Transaksi**.
- Form **Pindah Dana**: Tanggal, Dari Sumber, ke Sumber, Jumlah (Rp), Keterangan, tombol **Proses Pindah Dana**. Di bawahnya **Riwayat Pindah Dana**.
- Form **Tambah Dana**: Tanggal, Sumber Dana, Jumlah (Rp), Keterangan, tombol **Proses Tambah Dana**. Di bawahnya **Riwayat Tambah Dana**.
- **Kas Per Metode Pembayaran**: Total Cash dan Total QRIS.
- Kartu: **Total Saldo Keseluruhan**, **Total Fee Channel**, **HPP Efektif (Produksi+Fee Channel)**.
- **Kas Net Per Sumber Dana**: untuk **Cash** dan **QRIS**, masing-masing menampilkan **Saldo Akhir**, **Penjualan**, dan **Belanja**.
- Sumber Dana hanya dua: Cash dan QRIS. Rumus mengikuti Bagian 8.2.

**Selesai bila:** pengeluaran, Pindah Dana, dan Tambah Dana mengubah saldo per sumber dengan benar, rumus laba sesuai Bagian 8.2, Download PDF/CSV berisi angka yang sama dengan layar, dan Kasir tidak melihat form maupun tombol ubah.

### Fase 8 – QR Menu (Tunai) dan Notifikasi

**Tujuan:** pelanggan memesan sendiri dari HP-nya, kasir tinggal menyetujui.

- Web QR menu: pelanggan scan QR meja, melihat menu aktif tanpa login dan tanpa instal. Menu bertipe Pilihan meminta pelanggan memilih Hot atau Iced. Menu dengan "Stok habis" tidak bisa dipesan pada suhu yang bahannya habis.
- Pelanggan mengisi **Nama Pelanggan** (wajib) dan memilih Dine In (nomor meja terisi otomatis) atau Take Away. Delivery tidak tersedia di QR menu.
- Pembayaran **tunai**: pesanan berstatus PENDING_APPROVAL. Semua perangkat kasir aktif menerima notifikasi (suara, push, badge). Kasir memilih **Terima**, **Tolak** (alasan wajib), atau **Edit** dulu (misalnya hapus item habis).
- Saat APPROVED: pesanan masuk laporan, stok terpotong, dan kasir mencetak nota serta tiket dapur. Lanjut PREPARING, READY, COMPLETED. Untuk tunai, kasir menerima uang dan menyerahkan nota langsung ke pelanggan.
- Halaman status untuk pelanggan, dengan nomor antrean atau nama.
- Server memeriksa ketersediaan menu saat checkout. Proteksi spam: rate limit per IP dan meja.
- Pesanan tunai tanpa respons kasir lebih dari 10 menit menjadi EXPIRED dan pelanggan diarahkan ke kasir (P1).
- Notifikasi: FCM untuk push (butuh registrasi token perangkat) dan WebSocket saat aplikasi aktif. Bila push atau koneksi gagal, pesanan tetap muncul di Inbox QR saat refresh atau reconnect.
- QR menu butuh internet. Bila outlet offline, tampilkan pesan agar pelanggan memesan ke kasir.

**Selesai bila:** pesanan tunai dari HP pelanggan (lengkap dengan nama dan suhu) muncul di semua perangkat kasir aktif, bisa disetujui, masuk laporan dan stok, serta tercetak. Kegagalan push tidak menghilangkan pesanan.

### Fase 9 – QRIS Dinamis (Payment Gateway)

**Tujuan:** pelanggan membayar QRIS dari HP-nya dan pesanan otomatis diterima.

**Prasyarat:** payment gateway sudah dipilih dan merchant sudah terdaftar (Bagian 13).

- Di checkout QR menu, pelanggan bisa memilih **QRIS**. Server menghitung total, mengecek stok, lalu membuat tagihan QRIS dinamis lewat gateway dengan batas waktu bayar (status AWAITING_PAYMENT).
- Endpoint webhook publik (tanpa JWT): verifikasi tanda tangan gateway, cocokkan ID tagihan dan nominal, cek ulang status lewat API gateway, dan proses secara idempoten. Hasilnya pesanan **PAID dan APPROVED otomatis**, tanpa approval kasir.
- Pembayaran tercatat dengan metode QRIS dan masuk ke Sumber Dana QRIS di Summary Kas.
- Tagihan yang tidak dibayar sampai batas waktu menjadi EXPIRED tanpa memengaruhi laporan dan stok. Server juga mengecek status tagihan secara berkala bila webhook telat.
- Refund lewat gateway bila pesanan dibatalkan setelah lunas (oleh Admin dengan PIN Admin), dicatat sebagai REFUNDED (P1). Bila bahan ternyata habis setelah lunas, pesanan direfund.
- Rekonsiliasi harian antara laporan gateway dan data pembayaran, selisih ditandai.
- API key dan secret hanya di server. Sistem tidak pernah menyimpan data kartu atau e-wallet.
- Bangun lewat lapisan abstraksi provider agar gateway bisa diganti. Bila gateway bermasalah, pelanggan tetap bisa memilih Tunai.

**Selesai bila:** pembayaran uji berhasil end-to-end di sandbox lalu produksi, webhook palsu ditolak, webhook ganda tidak diproses dua kali, dan nominal serta referensi transaksi selalu cocok.

### Fase 10 – Kesiapan Produksi dan Rilis

**Tujuan:** memastikan aplikasi aman dan stabil dipakai di outlet sungguhan.

- Uji di HP dan tablet Android nyata (Android 7.0+), portrait dan landscape, termasuk beberapa merek HP untuk notifikasi dan battery optimization. Buat panduan pengaturan HP kasir.
- Uji skenario online/offline campuran, multi-perangkat, batas sesi offline 7 hari, dan upgrade migrasi SQLite pada tiap rilis.
- Uji konsistensi angka: Laporan Penjualan, Summary Penjualan, dan Summary Kas harus saling cocok, termasuk setelah Edit, Hapus, dan Reset.
- Uji keamanan (RBAC per hak akses, rate limit, HTTPS) dan uji beban dasar.
- Pasang monitoring (Crashlytics atau Sentry di aplikasi, log sinkronisasi di server).
- Backup MySQL harian dan uji restore berkala.
- UAT di outlet bersama pemilik produk.

**Selesai bila:** seluruh fitur P0 lulus UAT, tidak ada defect kritis terbuka, serta prosedur backup, restore, dan dukungan operasional tersedia.

## 10. Referensi: Status Pesanan

| Atribut | Nilai |
| --- | --- |
| order.status | AWAITING_PAYMENT, PENDING_APPROVAL, APPROVED, PREPARING, READY, COMPLETED, REJECTED, EXPIRED, CANCELLED |
| order.payment_status | UNPAID, PAID, REFUNDED |
| order.payment_method | CASH, QRIS |
| order.source | POS, QR, ONLINE_PLATFORM |
| order.order_type | DINE_IN, TAKE_AWAY, DELIVERY |
| item.tipe_suhu | HOT, ICED |

**Alur status ringkas:**

- Pesanan POS dan pesanan online: langsung **APPROVED**.
- QR tunai: PENDING_APPROVAL, lalu APPROVED (diterima kasir), REJECTED (ditolak), atau EXPIRED.
- QR QRIS: AWAITING_PAYMENT, lalu APPROVED otomatis setelah lunas, atau EXPIRED.
- Setelah APPROVED: PREPARING, READY, COMPLETED.
- Batal atau koreksi oleh Admin lewat Hapus atau Edit (Bagian 5 aturan 4). Stok dan laporan dikoreksi otomatis, data tidak dihapus fisik.

**Aturan laporan dan kas:**

- Laporan hanya menghitung order APPROVED ke atas yang tidak dihapus.
- AWAITING_PAYMENT dan PENDING_APPROVAL belum masuk laporan maupun stok.
- Penjualan per Sumber Dana mengikuti metode bayar: Cash masuk sumber Cash, QRIS masuk sumber QRIS.

## 11. Referensi: Gambaran Data dan API

Data berada di MySQL (server) dan SQLite (perangkat, untuk data yang perlu offline). Berikut kelompok tabel dan isinya secara garis besar. Nama kolom rinci ditentukan di ERD (Fase 0).

| Kelompok | Tabel | Catatan |
| --- | --- | --- |
| Akses | `users`, `roles`, `permissions`, `user_permissions`, `devices`, `audit_log` | `users`: nama, username, password dan PIN ter-hash, role, status. `permissions` adalah daftar izin per halaman dan aksi, `user_permissions` adalah hak akses pilihan Superadmin per akun. `devices`: kode perangkat otomatis, tanpa batas. `audit_log`: jejak audit untuk Edit/Hapus/Reset dan konfirmasi QRIS statis (tanpa halaman tampilan di aplikasi) |
| Katalog | `categories`, `menus`, `pricing_settings`, `channels` | `menus`: id menu, kategori, nama, tipe suhu (PILIHAN, HOT_ONLY, ICED_ONLY), harga jual, status aktif. `pricing_settings`: mode otomatis ON/OFF, markup %, pembulatan. `channels`: nama, kode, komisi % |
| Inventori | `ingredients`, `ingredient_packages`, `recipes`, `stock_additions`, `stock_movements` | `ingredients`: nama bahan dan satuan tetap (gram, ml, pcs, paket). `ingredient_packages`: nama kemasan, isi kemasan, harga kemasan, harga satuan, status push. `recipes`: menu, bahan, jumlah (bulat), tipe (UMUM, HOT_ONLY, ICED_ONLY). `stock_additions`: riwayat Tambah Stok. `stock_movements`: AWAL, MASUK, KELUAR, dan KOREKSI (dari Edit, Hapus, Reset) |
| Transaksi | `tables`, `orders`, `order_items`, `payments`, `order_status_log` | `tables`: No Meja, Nama Meja, token QR. `orders`: invoice, nama pelanggan, source, tipe pesanan, channel dan ID pesanan eksternal, status, metode bayar, diskon, total, fee channel, akun dan perangkat pembuat. `order_items`: menu, tipe suhu, qty, harga, diskon, total, HPP saat transaksi. `payments`: detail tagihan dan webhook QRIS dinamis |
| Keuangan | `expenses`, `fund_transfers`, `fund_additions` | `expenses`: tanggal dan waktu, nama, tipe (UMUM, BAHAN_BAKU), jumlah, keterangan, sumber dana (CASH, QRIS), akun pencatat. `fund_transfers`: Pindah Dana (dari sumber, ke sumber, jumlah, keterangan). `fund_additions`: Tambah Dana. Saldo per sumber dihitung dari tabel-tabel ini |
| Sistem | `notifications`, `device_push_tokens`, `sync_changes` | Notifikasi pesanan QR dan stok menipis, token FCM, perubahan untuk sync |

**Perubahan skema terhadap v2:**

- **Dihapus:** varian, modifier, harga per channel, tabel satuan, shift kas dan pergerakan kas, kategori pengeluaran, pengaturan sistem (`app_settings`), stok opname dan waste.
- **Diubah:** `menus` (tipe suhu, id menu), `channels` (kode), `recipes` (tipe), `orders` (nama pelanggan, metode CASH/QRIS, fee channel), `order_items` (tipe suhu, HPP saat transaksi), `expenses` (tipe dan sumber dana), `users` (PIN, status), `ingredients` (dipecah menjadi `ingredients` dan `ingredient_packages`).
- **Baru:** `roles`, `permissions`, `user_permissions`, `pricing_settings`, `stock_additions`, `fund_transfers`, `fund_additions`.

**Kelompok API** (prefiks `/api/v1`, semua non-publik butuh JWT dan dicek izinnya di server):

- Auth, Sync
- Akun (akun, role, hak akses)
- Katalog (menu, kategori, setting harga, channel, meja)
- Inventori (bahan baku, resep, stok)
- Transaksi (termasuk Hapus, Edit, Reset)
- Keuangan (pengeluaran, Pindah Dana, Tambah Dana)
- Laporan (Laporan Penjualan, Summary Kas dengan unduh PDF/CSV, Summary Penjualan)
- QR untuk kasir (daftar pesanan menunggu, terima, tolak)
- QR publik (menu, buat pesanan, status pesanan, buat tagihan QRIS, webhook gateway)
- Realtime (WebSocket dan registrasi token notifikasi perangkat)

Daftar endpoint dan skema rinci ditetapkan di spesifikasi OpenAPI pada Fase 0.

## 12. Kebutuhan Non-Fungsional

- **Performa:** aplikasi terbuka kurang dari 3 detik saat offline, katalog 500 menu tetap mulus, sync dalam batch (sekitar 200 record), tabel laporan memakai paginasi.
- **Keamanan:** HTTPS, hash password dan PIN Argon2/bcrypt, access token 15 menit plus refresh token, RBAC di server, rate limit endpoint publik, validasi input, enkripsi SQLite (SQLCipher) opsional.
- **Keandalan:** sync idempoten, retry dengan backoff, tidak ada hapus fisik, backup harian dan uji restore.
- **Kompatibilitas:** Android 7.0+ (API 24), HP dan tablet, portrait dan landscape.
- **UX:** bahasa Indonesia, tombol besar, format Rupiah, zona WIB, tabel responsif.
- **Observability:** Crashlytics atau Sentry di aplikasi, log sinkronisasi di server.

## 13. Keputusan dan Asumsi Default

**Sudah diputuskan:**

- Fokus 1 outlet, platform Android (HP dan tablet) dulu, tanpa PPN dan service charge.
- Metode bayar hanya Cash dan QRIS. Di kasir: QRIS statis (dikonfirmasi manual, tetap jalan offline). Di QR menu: QRIS dinamis lewat payment gateway.
- QR menu bersifat opsional: pelanggan boleh memesan lewat QR atau langsung ke kasir.
- Delivery hanya lewat channel (diinput manual), tanpa kurir sendiri dan ongkir.
- Diskon manual saja. Member dan voucher belum ada.
- Setiap transaksi punya Nama Pelanggan. Setiap menu punya Tipe Suhu.
- Kasir hanya melihat di semua Laporan. Kelola hanya untuk Admin dan Superadmin, Manajemen Akun hanya Superadmin.

**Perlu konfirmasi pemilik produk** (pakai default sampai dijawab):

| Pertanyaan | Default |
| --- | --- |
| Apakah Nama Pelanggan wajib diisi? | Wajib. Top 10 Pelanggan bergantung pada nama |
| Apa arti tombol Reset (Penjualan, Pengeluaran, Stok)? | Hapus lunak semua data pada Filter Periode aktif (Reset Stok: nilai stok kembali ke 0), dengan konfirmasi dan PIN Admin, tercatat di jejak audit. Data tidak hilang dari database |
| Apakah Kasir boleh melihat HPP dan laba di Summary Kas? | Boleh, mengikuti aturan "Laporan terbuka untuk semua role". Bila tidak boleh, sembunyikan kartu HPP, Laba Kotor, Laba Bersih, dan HPP Efektif untuk Kasir |
| Rumus laba | Laba Kotor = Penjualan − HPP. Laba Bersih = Laba Kotor − Fee Channel − pengeluaran Umum/lainnya. Pengeluaran Bahan Baku tidak dikurangkan lagi karena sudah di HPP |
| Metode bayar pesanan online | Dicatat sebagai QRIS (non-tunai) sebesar total pesanan. Fee Channel dicatat sebagai biaya dan tidak mengurangi saldo sumber dana |
| Apakah Tambah Stok otomatis membuat pengeluaran Bahan Baku? | Tidak otomatis. Pengeluaran bahan baku diinput terpisah di Laporan Pengeluaran. Satu kali simpan Tambah Stok sama dengan 1 kemasan (form belum punya kolom jumlah kemasan) |
| Berapa Isi Awal saat Push Semua ke Stok? | Sebesar 1 kemasan (Isi Awal = Isi Kemasan) |
| Bagaimana bahan bersatuan Paket (jasa)? | Ikut dihitung di HPP, tidak dilacak stoknya sehingga tidak bisa "habis" |
| Bagaimana menu Pilihan di harga otomatis? | Memakai HPP tertinggi antara Hot dan Iced |
| Basis 20% stok menipis | Dibandingkan total Isi Awal + Isi Masuk |
| Pembulatan "Otomatis" | Ke kelipatan Rp 100 terdekat |
| Maksud "halaman utama" untuk Laporan Penjualan | Tab pertama dan default di menu Laporan, bukan beranda aplikasi |
| Nilai tetap tanpa halaman Pengaturan | Sesi offline 7 hari, kedaluwarsa pesanan QR 10 menit, batas diskon tanpa PIN 20%, token 15 menit. Diubah di konfigurasi server |
| Merek dan tipe printer thermal | Bluetooth, mendukung ESC/POS, kertas 58 atau 80 mm. Uji 2–3 merek umum |
| Payment gateway mana (kandidat: Midtrans, Xendit, DOKU) dan kesiapan dokumen merchant | Belum ada default. **Fase 9 tidak dimulai sebelum gateway dipilih dan merchant terdaftar.** Urus pendaftaran paralel sejak awal |

## 14. Risiko Utama

| Risiko | Mitigasi |
| --- | --- |
| Edit, Hapus, atau Reset dipakai salah sehingga data penting hilang | Soft delete, konfirmasi, PIN Admin untuk Reset, jejak audit, dan backup harian |
| Angka laporan tidak cocok antar halaman | Satu sumber data dan rumus di Bagian 8.2, uji konsistensi di Fase 10 |
| Hitungan ganda biaya bahan (HPP dan pengeluaran Bahan Baku) | Laba Bersih tidak mengurangi pengeluaran Bahan Baku |
| HPP tidak valid karena resep atau harga satuan belum lengkap | Kartu "Dengan HPP Valid", menu tanpa HPP valid ditandai |
| Stok minus karena dua perangkat offline menjual bahan yang sama | Stok berbasis pergerakan, tanda audit, koreksi lewat Edit atau Reset Stok |
| Pendaftaran merchant gateway lambat sehingga Fase 9 tertunda | Mulai urus dokumen dan pemilihan gateway sejak Fase 0, bangun lewat abstraksi provider |
| Notifikasi QR tertunda karena battery optimization HP | WebSocket saat aplikasi aktif, FCM prioritas tinggi, Inbox QR sebagai cadangan, panduan pengaturan HP kasir |
| Printer Bluetooth beragam merek | Uji 2–3 merek umum, siapkan fallback bagikan PDF |
| Kasir salah menandai QRIS statis sudah lunas | Kasir wajib cek notifikasi uang masuk, setiap konfirmasi tercatat di jejak audit |
| HP kasir hilang atau disalahgunakan (tanpa batas dan cabut perangkat) | Superadmin menonaktifkan atau menghapus akun, ganti password dan PIN, setiap transaksi mencatat perangkat |
| QR menu tidak bisa dipakai saat outlet offline | Tampilkan arahan ke kasir. Mode LAN lokal menjadi fase lanjut |
| Update aplikasi merusak skema SQLite | Migrasi Drift berversi dan uji upgrade di tiap rilis |

## 15. Fase Lanjut (Di Luar Versi Ini)

- **Fitur v2 yang dihapus** bisa dikembalikan bila dibutuhkan: shift kas, varian dan modifier, harga per channel, stok opname dan waste, manajemen perangkat, halaman pengaturan dan audit log, foto nota.
- **iOS:** perlu pengujian ulang sync latar belakang dan notifikasi, karena batasan platform berbeda dari Android.
- **Multi-outlet:** menambah `outlet_id` di semua data dan migrasi di server serta semua perangkat. Perkiraan kasar 3–4 sprint tambahan.
- **Integrasi API resmi** GoFood, GrabFood, dan ShopeeFood (butuh kemitraan).
- **Member dan voucher**, serta integrasi akuntansi.
- **Mode LAN lokal** untuk QR menu saat internet outlet mati.
