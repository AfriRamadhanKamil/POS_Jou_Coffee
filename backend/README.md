# ☕ POS Jou Coffee — Backend API (Flask + MySQL/MariaDB)

Backend REST API & Realtime WebSocket service untuk **Jou Coffee POS**, dirancang dengan arsitektur **Offline-First**, Role-Based Access Control (**RBAC**), dan integrasi **QR Menu** + **Payment Gateway**.

---

## 🛠️ Tech Stack

- **Framework:** Python Flask (Application Factory & Blueprints)
- **Database:** MySQL/MariaDB melalui XAMPP untuk backend lokal; SQLite pada aplikasi mobile dan pengujian backend
- **ORM & Migrations:** SQLAlchemy 2.0 & Alembic / Flask-Migrate
- **Authentication:** Flask-JWT-Extended (15-min access token, refresh token, role claims)
- **Realtime:** Flask-SocketIO (WebSocket dengan Redis pub/sub)
- **Rate Limiting:** Flask-Limiter (Redis pada production)
- **Push Notification:** Firebase Cloud Messaging (opsional; service account dari environment)
- **Password & PIN Hash:** Argon2 / Scrypt (Werkzeug Security)
- **Server:** Gunicorn (gevent worker) + Nginx

---

## 📁 Struktur Direktori

```
backend/
├── app/
│   ├── __init__.py          # create_app() factory, error handlers, extensions init
│   ├── config.py            # Development, Testing, Production configurations
│   ├── extensions.py        # db, jwt, socketio, marshmallow, cors
│   ├── models.py            # Model registry for Alembic & DB reflection
│   ├── auth/                # Login, refresh token, PIN verification, devices, audit logs
│   ├── users/               # User CRUD (Kasir, Admin, Super Admin) & Device revoke
│   ├── catalog/             # POS Catalog, Menu, Categories, Modifiers, Sales Channels
│   ├── inventory/           # Units, Ingredients, BOM Recipes, Stock Movements, Opname, Purchases
│   ├── orders/              # Orders, Payments, Void (Admin PIN), Status Logs, QR Cash Approval
│   ├── public/              # Public QR Menu API, Dynamic QRIS payment, Webhook handler
│   ├── finance/             # Cash Shifts (buka/tutup shift), Cash In/Out, Expenses
│   ├── reports/             # Sales reports, Cash summary, Charts, Profit (COGS/HPP)
│   ├── tables/              # Table management & Signed QR token regeneration
│   ├── sync/                # Offline-Online Sync Engine (Push batch, Pull cursor)
│   ├── realtime/            # WebSocket socketio events & rooms
│   └── common/              # Base model, RBAC decorators, response wrappers
├── tests/
│   └── test_api.py          # Pytest suite untuk auth, catalog, order, QR, approval
├── .env.example             # Template konfigurasi environment
├── requirements.txt         # Daftar dependencies
├── run.py                   # Entry point aplikasi
└── seed.py                  # Initial database seeder
```

---

## 🚀 Quick Start Guide

### 1. Inisialisasi Virtual Environment & Install Dependencies

```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
python -m pip install -r .\backend\requirements.txt
```

### 2. Konfigurasi Environment Variable

Jika `backend\.env` belum ada, salin template berikut. Jika file itu sudah ada, jangan menimpanya karena mungkin berisi konfigurasi lokal:
```powershell
Copy-Item .\backend\.env.example .\backend\.env
```

Untuk database lokal dengan XAMPP:
1. Buka XAMPP Control Panel, lalu jalankan **MySQL**. Jika port MySQL XAMPP Anda bukan `3306`, sesuaikan URL di `backend\.env`.
2. Buka `http://localhost/phpmyadmin`, pilih **New**, lalu buat database bernama `jou_coffee`.
3. Pastikan `DATABASE_URL` di `backend\.env` menggunakan akun MySQL XAMPP. Konfigurasi default XAMPP biasanya menggunakan `root` tanpa password:
   ```env
   DATABASE_URL=mysql+pymysql://root:@127.0.0.1:3306/jou_coffee?charset=utf8mb4
   ```
   Jika Anda telah menetapkan password untuk akun `root`, masukkan password tersebut setelah `root:`. Jangan jalankan MySQL Docker bersamaan pada port yang sama.

Seeder dan server development memakai `DATABASE_URL` tersebut. Buat database `jou_coffee` terlebih dahulu melalui phpMyAdmin, lalu gunakan Flask-Migrate untuk membuat atau memperbarui tabel aplikasi. Backend memakai SQLite in-memory saat menjalankan pengujian; database SQLite ini terpisah dari SQLite persisten pada perangkat Flutter.

Untuk menerapkan migrasi dari folder utama repository:
```powershell
Push-Location .\backend
python -m flask --app app:create_app db upgrade
Pop-Location
```

Setelah mengubah model, buat migrasi baru, tinjau file yang dihasilkan, lalu terapkan:
```powershell
Push-Location .\backend
python -m flask --app app:create_app db migrate -m "Describe schema change"
python -m flask --app app:create_app db upgrade
Pop-Location
```

### Menjalankan Backend agar Bisa Diakses HP Fisik

1. Pastikan MySQL XAMPP aktif dan database `jou_coffee` sudah dibuat.
2. Dari folder utama repository, aktifkan virtual environment, terapkan migrasi, lalu isi data awal:
   ```powershell
   .\venv\Scripts\Activate.ps1
   Push-Location .\backend
   python -m flask --app app:create_app db upgrade
   Pop-Location
   python .\backend\seed.py
   ```
3. Jalankan server:
   ```powershell
   python .\backend\run.py
   ```
   Server development mendengarkan pada `0.0.0.0:5000`, agar dapat menerima koneksi LAN. `0.0.0.0` adalah alamat bind server, bukan alamat yang dimasukkan di aplikasi.
4. Cari IPv4 komputer dengan `ipconfig`. Pastikan HP dan komputer tersambung ke Wi-Fi yang sama dan profil jaringan Windows disetel **Private**.
5. Uji dari browser HP dengan membuka `http://<IP-KOMPUTER>:5000/api/v1/health`. Respons sukses menandakan API **dan database** dapat diakses. Jika status 503, lihat log terminal backend dan periksa MySQL/`DATABASE_URL`.
6. Di Android, jalankan aplikasi Flutter dengan URL yang sama, misalnya:
   ```powershell
   Set-Location .\mobile
   flutter run `
     --dart-define=API_BASE_URL=http://192.168.1.10:5000/api/v1 `
     --dart-define=QR_MENU_BASE_URL=http://192.168.1.10:5173
   ```
   Ganti kedua contoh IP dengan IPv4 komputer. Perintah ini harus menggunakan debug build; rilis production wajib menggunakan HTTPS.

Jika health check tidak dapat dibuka dari HP tetapi dapat dibuka di komputer, izinkan Python atau port TCP 5000 pada Windows Firewall untuk **Private networks** saja. Untuk QR Menu yang dijalankan melalui Vite, izinkan juga port TCP 5173. Dari PowerShell Administrator, aturan backend spesifik jaringan privat dapat dibuat dengan:
```powershell
New-NetFirewallRule -DisplayName "Jou Coffee API (Private LAN)" -Direction Inbound -Protocol TCP -LocalPort 5000 -Action Allow -Profile Private
```

Untuk QR Menu, buat aturan serupa dengan nama `Jou Coffee QR Menu (Private LAN)` dan port `5173`. Jangan gunakan aturan tersebut untuk profil Public. Jangan arahkan HP ke port MySQL `3306`; HP hanya berkomunikasi dengan Flask API, sementara API mengakses database XAMPP di komputer yang sama.

Untuk development satu server, Redis tidak wajib: Socket.IO berjalan dalam proses backend. `REDIS_URL` digunakan untuk production, sedangkan `SOCKETIO_MESSAGE_QUEUE` hanya perlu diisi bila sengaja memakai Redis pada setup development multi-process.

Backend lokal memakai Flask development server dan HTTP; jalankan hanya pada jaringan privat yang dipercaya. Kredensial contoh Midtrans pada `.env.example` bukan kredensial aktif. Pesanan dari web QR dibayar di kasir; endpoint gateway QRIS yang tersisa hanya mendukung tagihan lama dan perlu server key sandbox valid untuk dites. Jangan gunakan konfigurasi ini sebagai deployment production.

Production menolak konfigurasi yang tidak memiliki `DATABASE_URL` MySQL, `REDIS_URL`, `SECRET_KEY`, `JWT_SECRET_KEY`, `QR_HMAC_SECRET`, `PAYMENT_GATEWAY_SERVER_KEY`, dan `CORS_ORIGINS` khusus HTTPS. Rate limiting endpoint QR dan autentikasi menggunakan Redis production (`RATELIMIT_STORAGE_URI` dapat digunakan untuk override `REDIS_URL`). Secret aplikasi harus memiliki sedikitnya 32 karakter. HTTPS diasumsikan berakhir di satu reverse proxy tepercaya. Header keamanan ditambahkan ke respons; Sentry aktif bila `SENTRY_DSN` diatur. Simpan seluruh secret di environment/server secret manager, bukan di repository.

Panduan deploy, backup/restore, monitoring, load test, dan UAT tersedia di [backend/OPERATIONS.md](./OPERATIONS.md). Uji restore, load test staging, sandbox merchant, serta UAT pemilik outlet tetap harus dilakukan di lingkungan operasional.

### 3. Seed Database Awal

Jalankan script seeder untuk membuat tabel dan data akun awal:
```powershell
python backend/seed.py
```

Data akun bawaan:
- **Super Admin:** `username: superadmin`, `password: superadmin123`, `PIN: 999999`
- **Admin/Owner:** `username: admin`, `password: admin123`, `PIN: 123456`
- **Kasir:** `username: kasir`, `password: kasir123`, `PIN: 654321`

Akun tersebut hanya untuk development/demo. Ganti atau hapus sebelum production dan jangan gunakan kredensial contoh untuk deployment publik.

### 4. Menjalankan Server Development

```powershell
python backend/run.py
```
Server akan berjalan pada port `5000` (atau port yang diset pada `PORT`). Dari komputer yang sama, buka `http://127.0.0.1:5000/api/v1/health`; dari HP fisik gunakan `http://<IP-KOMPUTER>:5000/api/v1/health`.

### 5. Menjalankan Unit Tests

Jalankan dari folder `backend` supaya modul `app` ditemukan:
```powershell
Set-Location .\backend
..\venv\Scripts\python.exe -m pytest .\tests -q
```

---

## 🔒 Hak Akses Role (RBAC)

| Modul | Kasir | Admin/Owner | Super Admin |
|---|:---:|:---:|:---:|
| **POS & Order** | ✔ | ✔ | ✔ |
| **Approval Pesanan QR** | ✔ | ✔ | ✔ |
| **Katalog Menu** | Read-Only | CRUD | CRUD |
| **Bahan Baku & Resep** | ✖ | CRUD | CRUD |
| **Stok (Masuk, Opname, Waste)** | ✖ | CRUD | CRUD |
| **Shift & Kas Laci** | ✔ | ✔ | ✔ |
| **Pengeluaran** | Lihat + Tambah | CRUD | CRUD |
| **Laporan Penjualan & Grafik** | Lihat (tanpa laba) | Lihat + Laba | Lihat + Laba |
| **Akun Kasir** | ✖ | CRUD (Maks 1) | CRUD |
| **Akun Admin** | ✖ | ✖ | CRUD |
| **Audit Logs & Perangkat** | ✖ | Cabut Perangkat | Audit Log + Semua |

---

## 📡 Daftar Endpoint API Utama (`/api/v1`)

### 1. Auth & Pengguna
- `POST /api/v1/auth/login` — Login username/password + device registration
- `POST /api/v1/auth/refresh` — Refresh expired access token
- `POST /api/v1/auth/verify-pin` — Verifikasi 6-digit PIN kasir/admin
- `GET/POST/PATCH/DELETE /api/v1/users` — Kelola pengguna sesuai hierarki role
- `GET/DELETE /api/v1/devices` — Kelola & cabut perangkat kasir

### 2. POS & Katalog
- `GET /api/v1/menus/catalog` — Katalog lengkap untuk UI POS kasir (1 call)
- `POST /api/v1/orders` — Buat pesanan (POS / Online Channel); wajib membawa `idempotency_key`
- `GET /api/v1/orders` dan `GET /api/v1/orders/{id}` — Riwayat dan detail pesanan; daftar dapat difilter dengan `status`, `start_date`, `end_date`, dan `cashier_id`
- `PATCH /api/v1/orders/{id}/status` — Ubah status (PREPARING, READY, COMPLETED)
- `POST /api/v1/orders/{id}/payments` — Catat pembayaran tunai / QRIS statis; wajib membawa `idempotency_key`
- `POST /api/v1/orders/{id}/void` — Void transaksi (wajib PIN Admin, auto-revert stok)

Pesanan POS Dine In menerima `table_number` manual (maksimal 50 karakter), yang disimpan bersama order dan dicetak pada struk. Diskon order di atas `MAX_ORDER_DISCOUNT_PERCENT` memerlukan token persetujuan singkat dari `POST /api/v1/auth/verify-pin` dengan `role: "admin"`; default batasnya 10% dan token berlaku 5 menit. QRIS statis dicatat pada audit log.

Pesanan `DELIVERY` wajib menyertakan `channel_id` dan `external_order_id`; harga diambil dari harga menu per channel, komisi dihitung server, dan ID eksternal yang sama tidak membuat order kedua.

### 3. QR Menu (Publik & Kasir)
- `GET /api/v1/public/qr/{token}/menu` — Buka menu pelanggan dan channel aktif yang memiliki `delivery_url` via QR tanpa login
- `POST /api/v1/public/qr/{token}/orders` — Kirim pesanan Dine In / Take Away dengan nama pelanggan dan nomor HP opsional; pesanan dibayar di kasir, dibatasi default 10 permintaan per menit per IP dan 60 per menit per token QR (`QR_ORDER_RATE_LIMIT`, `QR_ORDER_TABLE_RATE_LIMIT`), serta menerima `Idempotency-Key` untuk retry aman
- `PATCH /api/v1/channels/{id}` — Atur atau hapus `delivery_url` channel (URL HTTP/HTTPS); hanya link channel yang diatur yang tampil di web QR untuk pilihan Delivery
- `GET /api/v1/public/orders/{id}/status` — Cek status pesanan pelanggan
- `POST /api/v1/orders/{id}/payments` — Kasir mencatat pembayaran tunai / QRIS statis; diperlukan sebelum menerima pesanan QR
- `POST /api/v1/orders/{id}/approve` — Kasir menerima pesanan QR yang sudah dibayar
- `POST /api/v1/public/payments/webhook` — Webhook otomatis terverifikasi dari gateway
- `GET /api/v1/orders/pending-approval` — Inbox pesanan QR tunai untuk kasir
- `POST /api/v1/orders/{id}/approve` — Kasir terima pesanan (auto-potong stok)
- `POST /api/v1/orders/{id}/reject` — Kasir tolak pesanan dengan alasan wajib

Socket.IO namespace `/ws` memerlukan JWT access token saat koneksi (`auth: {token: ...}`); event `join_device` hanya dapat bergabung ke room perangkat pada device ID yang sama dengan token. Daftarkan token push FCM perangkat melalui `POST /api/v1/devices/fcm-token` dengan body `{"token":"..."}` dan access token perangkat. Pengiriman push aktif setelah `FCM_SERVICE_ACCOUNT_FILE` menunjuk file service account Firebase di server. Jika Firebase tidak tersedia, pesanan tetap tersimpan dan dapat diproses melalui inbox kasir.

Endpoint gateway QRIS hanya untuk pesanan lama dan memerlukan autentikasi kasir/admin; alur web QR baru tidak membuat tagihan. Provider default adalah Midtrans sandbox (`PAYMENT_GATEWAY_PROVIDER`); integrasinya berada di `app/payments/providers.py`. Tagihan hanya diterbitkan bila stok resep tersedia. Webhook diverifikasi dengan signature dan status API provider; callback duplikat idempoten, sedangkan status `expire`/`cancel`/`deny` menandai order `EXPIRED`. End-to-end sandbox masih memerlukan kredensial merchant valid dari environment dan callback webhook yang dapat dijangkau.

### 4. Inventori & Resep
- `GET/POST /api/v1/ingredients` — Master bahan baku & saldo stok
- `GET/POST /api/v1/recipes` — Resep (Bill of Materials) & kalkulasi otomatis HPP
- `GET /api/v1/inventory/stock-balances` — Saldo stok per bahan baku
- `POST /api/v1/stock/movements` — Catat waste / penyesuaian stok dengan `idempotency_key`
- `POST /api/v1/stock/opname` — Stok opname & auto-balancing dengan `idempotency_key`
- `POST /api/v1/purchases` — Pembelian bahan baku dengan `idempotency_key`

### 5. Keuangan & Laporan
- `POST /api/v1/shifts/open` & `POST /api/v1/shifts/{id}/close` — Buka/tutup shift kasir; keduanya memerlukan `idempotency_key`
- `GET /api/v1/shifts/current` dan `GET /api/v1/shifts` — Ringkasan shift aktif milik kasir dan riwayat shift
- `POST /api/v1/cash-movements` — Catat kas masuk/keluar dengan `idempotency_key`
- `GET/POST /api/v1/expenses` — Catat pengeluaran operasional; POST memerlukan `idempotency_key`
- `GET /api/v1/reports/sales` — Laporan penjualan dengan filter tanggal, tipe, channel, metode bayar, dan kasir; ringkasan memisahkan komisi platform dan pendapatan bersih
- `GET /api/v1/reports/cash-summary` — Rekapitulasi kas vs non-tunai
- `GET /api/v1/reports/charts` — Grafik penjualan harian/jam, menu terlaris, tipe pesanan, dan channel
- `GET /api/v1/reports/profit` — Laporan laba kotor (Omzet − HPP) [Khusus Admin/Super Admin]

### 6. Offline-Online Sync
- `POST /api/v1/sync/push` — Batch push dari SQLite mobile (idempoten via `idempotency_key`)
- `GET /api/v1/sync/pull?cursor=N` — Incremental pull data sejak `server_version` terakhir
