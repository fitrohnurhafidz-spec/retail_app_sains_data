# Pengembangan Prototipe Aplikasi Retail Cerdas untuk Manajemen Penjualan, Stok, dan Laporan Toko Berbasis Sains Data

## 1. Pendahuluan
Aplikasi retail cerdas ini dikembangkan sebagai prototipe yang menggabungkan operasional toko sehari-hari dengan pendekatan sains data. Judul proyeknya, **Pengembangan Prototipe Aplikasi Retail Cerdas untuk Manajemen Penjualan, Stok, dan Laporan Toko Berbasis Sains Data**, secara langsung menggambarkan tiga fokus utama aplikasi: (1) pencatatan penjualan melalui kasir (POS), (2) manajemen stok barang, dan (3) pelaporan toko yang dilengkapi analisis sains data. Dalam proses pengembangannya, aplikasi tidak hanya berhenti pada fitur operasional, tetapi juga diperbarui agar siap digunakan secara lebih rapi, modern, dan terkontrol berdasarkan peran pengguna.

Aplikasi ini dibangun menggunakan Flutter untuk antarmuka (Android/iOS/Web) dan Supabase sebagai backend (database PostgreSQL + autentikasi). Pemilihan teknologi ini memungkinkan prototipe berjalan lintas platform tanpa menulis ulang kode, sekaligus menyimpan data transaksi dan inventori secara terpusat.

## 2. Tujuan Pengembangan
Tujuan utama aplikasi adalah membantu pemilik/operator toko kecil hingga menengah agar:
1. Mencatat penjualan lebih cepat dan akurat.
2. Mengetahui kondisi stok secara real-time.
3. Memperoleh laporan penjualan harian/bulanan yang terstruktur.
4. Mengambil keputusan bisnis berbasis data, bukan perkiraan.
5. Mengatur hak akses pengguna sesuai jabatan (kasir, admin, owner).

Secara teknis, prototipe ini juga menjadi sarana implementasi Vibe Coding dan integrasi sains data pada konteks ritel.

## 3. Ruang Lingkup Fitur (Progress Aplikasi)
Berdasarkan progres pengembangan, aplikasi mencakup fitur berikut.

### A. Alur Autentikasi
- Pada saat aplikasi pertama kali berjalan, sistem mengecek session Supabase Auth.
- Jika pengguna belum terautentikasi, aplikasi diarahkan ke halaman Login/Register terlebih dahulu.
- Jika sudah terautentikasi, aplikasi masuk ke Dashboard dengan tab awal **Kasir**.
- Autentikasi menggunakan email dan password Supabase.
- Peran (role) disimpan pada user metadata (dan didukung tabel `profiles`) untuk kebutuhan pengaturan hak akses.

### B. Halaman Kasir (Modern POS Layout)
- Optimalkan pencarian produk karena stok barang cukup banyak:
  - Search bar untuk nama/kode/SKU/kategori.
  - Filter kategori (chip horizontal) untuk mempersempit tampilan.
- Layout khas kasir minimarket/retail:
  - Sisi kiri: katalog barang (grid responsif).
  - Sisi kanan: keranjang belanjaan.
- Keranjang menampilkan:
  - daftar item,
  - perubahan qty (+/-),
  - total harga,
  - metode pembayaran (Cash/QRIS/Debit/Transfer),
  - input uang dibayar (untuk Cash),
  - kembalian otomatis.
- Proses checkout menyimpan transaksi header + detail item ke Supabase dan mengurangi stok.

### C. Halaman Manajemen Stok
- Tampilan daftar produk dengan pencarian dan status stok (Aman/Menipis/Habis).
- Banner peringatan stok kritis yang dapat diklik untuk memfilter barang kritis.
- Pengelolaan penuh untuk role admin/owner:
  - FAB “Tambah Produk Baru”.
  - Aksi per item: Restock (+), Edit, Hapus.
  - Dialog form tambah/edit (nama, kategori, harga, stok, stok minimum, SKU).
  - Dialog restock cepat dengan input jumlah tambah.
  - Konfirmasi sebelum hapus.
- Role kasir hanya dapat melihat stok (tanpa aksi manajemen).

### D. Halaman Laporan
- Tab Ringkasan berisi:
  - Omzet hari ini, minggu ini, bulan ini.
  - Jumlah transaksi dan produk terjual.
  - Jumlah stok menipis.
  - 5 produk terlaris.
- Tab Grafik menampilkan tren pendapatan 7 hari terakhir (bar chart).
- Tab Riwayat menampilkan transaksi terbaru dengan expand detail item.
- Komponen preview laporan dengan toggle harian/bulanan.
- Tombol Ekspor (salin ke clipboard) dan Preview/Cetak untuk kemudahan distribusi laporan.

### E. Role-Based Access Control (RBAC)
- **Kasir**: Kasir + Lihat Stok (Laporan tersembunyi).
- **Admin**: Kasir + Manajemen Stok Penuh.
- **Owner**: Semua halaman termasuk Laporan Toko lengkap & Grafik.
- Navigasi bottom bar menyesuaikan role pengguna yang sedang login.

## 4. Arsitektur dan Teknologi
### A. Frontend
- Flutter 3.x (Material 3)
- Paket: `supabase_flutter`, `fl_chart`, `intl`, `google_fonts`, `http`

### B. Backend
- Supabase Auth (email/password)
- PostgreSQL:
  - `products`
  - `transactions`
  - `transaction_details`
  - `profiles` (role)

### C. Pola Kode
- Singleton service untuk akses Supabase (`SupabaseService.instance`).
- State management berbasis `StatefulWidget` (cukup untuk prototipe).
- Pemisahan layar (screens), model, dan service.

## 5. Pemodelan Data
### A. Produk
- ID, nama, kategori, harga, stok, stok minimum, SKU (opsional).

### B. Transaksi
- Header: id, total amount, metode pembayaran, waktu.
- Detail: relasi ke transaksi dan produk, jumlah, subtotal.

### C. Pengguna
- Auth: email/password.
- Role: owner/admin/kasir (disimpan metadata dan/atau tabel profiles).

## 6. Proses Bisnis Utama (Alur Data)
### 1. Login
1. Cek session.
2. Jika tidak ada → halaman Login/Register.
3. Jika ada → Dashboard (tab Kasir).
4. Role menentukan tab dan akses fitur.

### 2. Transaksi
1. Cari produk (search + filter kategori).
2. Tambahkan ke keranjang.
3. Validasi stok.
4. Tentukan metode bayar dan jumlah bayar.
5. Checkout → simpan header + detail.
6. Stok berkurang (via RPC/fallback update).

### 3. Stok
1. Admin/owner mengelola produk (tambah/edit/restock/hapus).
2. Sistem memantau status stok.
3. Banner kritis dapat memfilter barang berisiko.

### 4. Laporan
1. Ambil data revenue & transaksi berdasarkan rentang.
2. Tampilkan ringkasan, grafik, riwayat.
3. Preview/ekspor/cetak laporan sesuai role owner.

## 7. Pembaruan UI/UX (Progress Terbaru)
- Palet modern (indigo–emerald) dan tema global konsisten.
- Komponen input/form yang lebih rapi.
- Navigasi bawah yang rapi dan sesuai role.
- Search bar dengan gradasi dan filter kategori.
- Card produk dan banner stok yang lebih menarik.
- Layout POS yang responsif untuk mobile & web.

## 8. Sains Data (Modul Pengembangan Lanjutan)
Selain operasional, aplikasi mengarah pada pengembangan analytik:
- **Forecasting permintaan stok** (supervised learning): prediksi kebutuhan stok berdasarkan histori penjualan.
- **Clustering performa produk** (unsupervised learning/K-Means): segmentasi fast/moderate/slow-moving.
- **AI Smart Insight**: ringkasan naratif dari hasil analisis agar pemilik toko mudah mengambil keputusan.

Modul ini memperkuat nilai aplikasi dari sekadar kasir menjadi alat pengambil keputusan berbasis data.

## 9. Keamanan dan Kontrol Akses
- Autentikasi berbasis Supabase Auth.
- Role menentukan visibilitas fitur (RBAC).
- Kebijakan data di database dapat diperkuat dengan RLS (Row Level Security) untuk produksi.
- Validasi input (email, password, qty, stok) pada sisi aplikasi.

## 10. Kelebihan Prototipe
- Lintas platform (mobile/web) dengan satu codebase.
- Operasional toko terpusat (penjualan + stok + laporan).
- UI modern dan responsif.
- Struktur kode terorganisir (screens/model/service).
- Siap dikembangkan ke fitur analytics tingkat lanjut.

## 11. Tantangan dan Batasan
- Rate limit autentikasi Supabase (mis. “email rate limit exceeded”) pada testing intensif.
- Validasi backend (RLS) perlu disesuaikan untuk produksi.
- State management masih sederhana (StatefulWidget), cocok prototipe.
- Fitur cetak/ekspor PDF/DOCX belum native (saat ini preview/clipboard; bisa dikembangkan).

## 12. Kesimpulan
Aplikasi ini bukan sekadar kasir digital, tetapi prototipe platform retail cerdas yang mengintegrasikan penjualan, stok, laporan, dan persiapan analytics sains data. Dengan UI modern, RBAC, dan data tersentralisasi di Supabase, aplikasi melayani kebutuhan operasional sehari-hari sekaligus menjadi fondasi pengambilan keputusan bisnis. Progress terbaru membuat alur autentikasi, kasir, stok, dan laporan lebih rapi, aman berbasis role, dan nyaman digunakan di mobile maupun web. Dengan pengembangan lanjutan (forecasting, clustering, export PDF/DOCX), aplikasi siap berkembang dari prototipe menjadi sistem toko yang lebih lengkap.
