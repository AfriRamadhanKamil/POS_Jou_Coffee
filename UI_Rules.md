# Aturan UI — JOU Coffee POS

> Palet warna di bawah diambil langsung dari screenshot aplikasi (kode hex diukur dari piksel).
> Font dan radius adalah perkiraan dari tampilan; sesuaikan jika kode aslinya berbeda.
> Letakkan file ini di root repositori agar mudah ditemukan tim (atau dirujuk asisten AI seperti Claude Code).

## 1. Prinsip umum

1. **Konsisten**: aksi yang sama selalu memakai nama dan tampilan yang sama di semua menu.
2. **Hangat dan ringkas**: nuansa kopi (cokelat dan oranye karamel) di atas latar krem lembut. Ruang kosong dipertahankan agar kasir bisa membaca cepat.
3. **Satu aksi utama per layar**: di POS, aksi utamanya menambah menu ke keranjang lalu membayar.
4. **Bisa dibaca saat sibuk**: teks, tombol, dan status harus jelas dalam sekali lihat, termasuk di tablet kasir.

## 2. Design tokens

Semua gaya memakai token berikut. **Dilarang** menulis warna atau ukuran langsung (hardcode) di komponen.

```css
:root {
  /* ===== Warna merek (dari screenshot) ===== */
  --color-brand-dark:  #8B4513;  /* judul, label, ikon, teks utama */
  --color-brand-light: #D2691E;  /* harga, aksen, ujung terang gradien */
  --gradient-brand: linear-gradient(135deg, #8B4513 0%, #D2691E 100%);
  /* dipakai: tab aktif, tombol "Tambah", kotak total, ikon logo */

  /* ===== Latar dan permukaan ===== */
  --color-bg:           #F2EEEB;  /* latar halaman (krem keabu-abuan) */
  --color-surface:      #FFFFFF;  /* kartu utama, kartu menu, input */
  --color-surface-soft: #FAF8F7;  /* bar tab */
  --color-chip:         #F9F5F2;  /* chip tanggal, tombol kecil di header */
  --color-border:       #E8DAD0;  /* border kartu dan input */
  --color-accent-soft:  #F7E3C2;  /* latar ikon (mis. ikon keranjang) */
  --color-selected:     #E8E5E2;  /* pilihan aktif (mis. platform "Offline") */

  /* ===== Teks ===== */
  --color-text:        #8B4513;   /* teks utama (kontras 7.1:1 di putih) */
  --color-text-muted:  #8A6A52;   /* teks pendukung, tab nonaktif (4.9:1) */
  --color-placeholder: #A38670;   /* placeholder input */
  --color-price:       #B8501A;   /* harga sebagai teks kecil (5.0:1) */

  /* ===== Status ===== */
  --color-danger:        #EF4444; /* badge notifikasi, ikon Keluar */
  --color-danger-text:   #B91C1C; /* teks pesan error (5.9:1) */
  --color-danger-bg:     #FDF1F1;
  --color-danger-border: #FBD2D1;
  --color-info-from: #3B82F6;     /* tombol "Open Bills" */
  --color-info-to:   #2563EB;
  --gradient-info: linear-gradient(135deg, #3B82F6 0%, #2563EB 100%);

  /* ===== Platform pesanan ===== */
  --color-platform-bg:     #F4F9FC;
  --color-platform-border: #C6EAF9;  /* garis putus-putus */
  --color-platform-label:  #0077B6;  /* label "Platform Pesanan" */
  --color-gofood:     #00AAED;
  --color-grabfood:   #00B14F;
  --color-shopeefood: #EE4D2D;

  /* ===== Tipografi ===== */
  --font-body:    "Poppins", system-ui, sans-serif;   /* perkiraan */
  --font-display: "Playfair Display", Georgia, serif; /* hanya untuk logo "JOU Coffee POS" */
  --font-size-sm:   0.8125rem;  /* 13px */
  --font-size-base: 0.9375rem;  /* 15px */
  --font-size-lg:   1.25rem;    /* 20px */
  --font-size-xl:   1.5rem;     /* 24px, judul halaman */

  /* ===== Jarak (kelipatan 4px) ===== */
  --space-1: 4px;  --space-2: 8px;  --space-3: 12px;
  --space-4: 16px; --space-6: 24px; --space-8: 32px;

  /* ===== Bentuk (perkiraan) ===== */
  --radius-input: 10px;
  --radius-card:  14px;   /* kartu menu */
  --radius-panel: 20px;   /* kartu utama */
  --radius-pill:  999px;  /* chip, tab, tombol header */

  --shadow-soft: 0 4px 12px rgba(139, 69, 19, 0.12); /* bayangan bernuansa cokelat, bukan abu-abu */
}
```

### Aturan warna

- **Cokelat `--color-brand-dark`** adalah warna teks dan ikon default. Jangan pakai hitam murni.
- **Gradien merek** hanya untuk elemen yang paling penting: tab aktif, tombol "Tambah", dan kotak total. Jangan dipakai sebagai hiasan latar.
- **Biru (`--gradient-info`)** khusus untuk "Open Bills" agar terbedakan dari aksi menambah item. Jangan tambah tombol biru lain tanpa alasan.
- **Merah** hanya untuk peringatan, badge notifikasi, dan aksi keluar.
- **Warna platform** (GoFood, GrabFood, ShopeeFood) hanya dipakai pada logo dan label platform masing-masing.

### Catatan kontras (hasil pengukuran dari warna di screenshot)

| Kombinasi | Rasio | Keterangan |
|---|---|---|
| `#8B4513` di putih | 7.1:1 | Lolos untuk semua ukuran teks |
| `#D2691E` di putih | 3.6:1 | **Tidak lolos** untuk teks kecil; pakai `--color-price` (`#B8501A`) |
| Teks putih di `#D2691E` | 3.6:1 | Lolos hanya untuk teks besar/tebal (≥ 18px tebal). Pada tombol "Tambah", gunakan teks ≥ 16px tebal atau gelapkan ujung gradien |
| Tab nonaktif asli `#B88D6E` | 3.0:1 | **Tidak lolos**; pakai `--color-text-muted` |
| Placeholder asli `#CAAB94` | 2.2:1 | Terlalu pucat; pakai `--color-placeholder` |
| Label platform asli `#00AAED` | 2.5:1 | **Tidak lolos** sebagai teks kecil; pakai `--color-platform-label` |

Token di atas sudah memakai versi yang lebih gelap untuk teks. Warna aslinya cukup dipertahankan untuk ikon, garis, dan latar.

## 3. Tipografi

- Satu font utama untuk seluruh UI; font serif hanya untuk logo.
- Judul halaman (mis. "Point of Sale") 24px tebal berwarna `--color-text`.
- Label form 15px semi-tebal; teks isi 15px; teks pendukung minimal 13px.
- Gunakan **sentence case** untuk label dan tombol ("Nama pelanggan", "Tambah").
- Angka uang selalu diawali "Rp", memakai pemisah titik ribuan ("Rp 3.000"), dan rata kanan pada tabel dan ringkasan.

## 4. Layout

- Halaman POS memakai dua kolom: **daftar menu** di kiri (fleksibel) dan **keranjang** di kanan (lebar tetap, bisa di-scroll sendiri).
- Urutan header: logo → tanggal/waktu → akun → aksi cepat (QR Menu, Pesanan Masuk, Notifikasi, Online).
- Navigasi utama berupa bar tab dengan ikon + teks. Tab aktif memakai gradien merek; tab nonaktif memakai `--color-text-muted`. Kelompokkan tab dengan garis pemisah tipis (POS/Online · Laporan–Grafik · Stok–Aset · Akun).
- Kartu menu disusun dalam grid; lebar kartu seragam.
- Desain **mobile/tablet-first**; kolom keranjang pindah ke bawah atau menjadi panel geser di bawah 1024px.

## 5. Komponen

### Tombol
| Jenis | Tampilan | Contoh |
|---|---|---|
| Primary | Gradien merek, teks putih tebal | "Tambah", "Bayar" |
| Info | Gradien biru, teks putih | "Open Bills" |
| Secondary / chip | Latar `--color-chip`, border `--color-border`, teks cokelat, bentuk pill | "QR Menu", "Ganti PW" |
| Danger | Latar `--color-danger-bg`, border `--color-danger-border`, teks `--color-danger` | "Keluar" |

- Tinggi minimal **44px** untuk tombol utama di area POS (kasir sering memakai layar sentuh).
- Maksimal **satu** tombol primary per kartu atau panel.
- Aksi yang menghapus atau tidak bisa dibatalkan wajib memakai dialog konfirmasi.
- Saat proses berjalan: tombol dinonaktifkan dan menampilkan indikator loading.

### Kartu menu
- Isi: nama menu (semi-tebal, `--color-text`), tag varian (mis. "Hot/Iced") dalam pill, harga (`--color-price`, tebal), tombol "Tambah" selebar kartu.
- Latar putih, border `--color-border`, radius `--radius-card`.

### Kartu total
- Latar gradien merek, teks putih. "Total" dibuat lebih besar dan tebal daripada "Subtotal", dipisahkan garis tipis semi-transparan.

### Form
- Label di atas input, warna `--color-text`; placeholder **bukan** pengganti label.
- Input: latar putih, border `--color-border`, radius `--radius-input`, tinggi minimal 44px.
- Fokus: border berubah ke `--color-brand-light` plus cincin fokus (outline) 2px yang jelas.
- Pesan error di bawah field memakai `--color-danger-text`, menjelaskan apa yang salah dan cara memperbaikinya.
- Tandai field wajib dengan teks "(wajib)"; field opsional seperti No. Telepon cukup tanpa tanda.

### Badge notifikasi
- Lingkaran `--color-danger` dengan angka putih, di sudut kanan atas tombol. Sembunyikan jika jumlahnya 0.

### Pemilih platform pesanan
- Kotak latar `--color-platform-bg` dengan border putus-putus `--color-platform-border`.
- Satu pilihan aktif sekaligus: latar `--color-selected`, border `--color-brand-dark`. Default: "Offline".
- Ikon platform memakai warna merek platform; teks label memakai warna yang lolos kontras.

## 6. Status antarmuka

Setiap daftar atau panel data wajib menangani empat status:

1. **Loading**: skeleton atau indikator, bukan area kosong.
2. **Empty**: jelaskan kenapa kosong dan tawarkan aksi ("Belum ada menu di kategori ini. Pilih kategori lain").
3. **Error**: jelaskan masalah dan sediakan tombol "Coba lagi".
4. **Sukses**: konfirmasi singkat dengan nama aksi yang sama ("Simpan" → "Tersimpan").

Keranjang kosong menampilkan Subtotal dan Total "Rp 0" serta tombol pembayaran dinonaktifkan sampai ada item.

## 7. Teks dan bahasa (microcopy)

- Bahasa Indonesia yang ringkas dan ramah; kalimat aktif.
- Satu istilah untuk satu hal: pilih "Keranjang" (bukan campur dengan "Troli"), "Pesanan Masuk" (bukan "Order Masuk").
- Pesan error tidak meminta maaf berlebihan dan tidak menyalahkan pengguna.
  - Kurang baik: "Terjadi kesalahan."
  - Lebih baik: "Nomor telepon harus 10–13 digit. Periksa kembali angkanya."
- Singkatan seperti "PW" hanya dipakai di tombol yang ruangnya sempit; di tempat lain tulis lengkap ("Ganti kata sandi").

## 8. Aksesibilitas

- Kontras teks minimal **4.5:1** (teks besar minimal 3:1); lihat tabel di bagian 2.
- Jangan sampaikan informasi hanya lewat warna. Status pesanan atau platform harus punya ikon atau teks.
- Semua elemen interaktif bisa dioperasikan dengan keyboard dan punya indikator fokus yang jelas.
- Ikon tanpa teks (mis. ikon notifikasi saja) wajib punya `aria-label`.
- Hormati `prefers-reduced-motion`.

## 9. Animasi

- Animasi hanya untuk merespons aksi pengguna: item masuk keranjang, panel terbuka, konfirmasi tersimpan.
- Durasi 150–250 ms; hindari animasi yang berulang terus.

## 10. Checklist sebelum merge

- [ ] Hanya memakai token, tanpa warna atau ukuran hardcode
- [ ] Teks memakai `--color-text`, `--color-text-muted`, atau `--color-price` (bukan warna aksen terang)
- [ ] Tampil benar di lebar 360px, 768px, dan 1280px
- [ ] Empat status (loading, empty, error, sukses) ditangani
- [ ] Bisa dioperasikan hanya dengan keyboard
- [ ] Istilah dan teks sesuai pedoman microcopy