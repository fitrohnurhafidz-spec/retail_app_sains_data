# Artikel / Dokumen Knowledge Domain

## 1. Judul
**Prototipe Aplikasi Retail Cerdas (POS + Manajemen Stok + Laporan) berbasis Flutter & Supabase**

## 2. Domain Masalah
Domain utama yang ditangani adalah **operasional toko retail skala kecil-menengah** (toko kelontong/minimarket), yang meliputi:
- transaksi penjualan (Point of Sale / kasir),
- manajemen stok barang,
- pencatatan dan pelaporan penjualan,
- kontrol akses pengguna berdasarkan peran (role-based access control).

Masalah utama yang ingin diselesaikan:
1. **Pencatatan transaksi manual** yang rawan salah hitung dan sulit direkap.
2. **Stok tidak terpantau real-time**, sehingga risiko stok habis/menipis tinggi.
3. **Laporan penjualan** tidak terstruktur dan sulit dievaluasi (harian/bulanan).
4. **Kontrol akses** tidak terstandardisasi (siapa boleh melihat/ubah data).

## 3. Entitas Domain
Entitas penting dalam aplikasi:
- **Produk (`products`)**: id, nama, kategori, harga, stok, stok minimum, SKU.
- **Transaksi (`transactions`)**: id, total amount, metode pembayaran, waktu transaksi.
- **Detail Transaksi (`transaction_details`)**: relasi transaksi-produk, jumlah, subtotal.
- **Pengguna (`auth.users` + `profiles`)**: email, role (owner/admin/kasir).
- **Keranjang (runtime UI)**: kumpulan produk sementara untuk satu transaksi.

## 4. Aktor (Role)
- **Kasir**:
  - Melakukan transaksi penjualan.
  - Melihat stok barang (read-only).
  - Tidak dapat mengakses laporan toko.
- **Admin**:
  - Semua kemampuan Kasir.
  - Mengelola stok (tambah/edit/hapus produk, restock).
  - Tidak mengakses laporan owner (sesuai kebijakan app).
- **Owner**:
  - Akses penuh (Kasir + Admin + Laporan toko).
  - Melihat ringkasan omzet harian/bulanan, grafik, riwayat transaksi.
  - Ekspor/preview laporan.

## 5. Proses Bisnis Utama
### A. Transaksi Penjualan (POS)
1. Kasir mencari produk (search + filter kategori).
2. Produk dimasukkan ke keranjang (qty bertambah).
3. Sistem menghitung total otomatis.
4. Kasir memilih metode bayar (Cash/QRIS/Debit/Transfer).
5. Jika Cash: input uang dibayar, sistem hitung kembalian.
6. Proses checkout menyimpan header transaksi dan detail item.
7. Stok produk berkurang sesuai qty.

### B. Manajemen Stok
1. Tambah produk baru (nama, kategori, harga, stok, stok min, SKU).
2. Edit detail produk.
3. Restock cepat (menambah stok).
4. Hapus produk.
5. Peringatan stok menipis/habis berdasarkan `stock < minStock` atau `stock <= 0`.
6. Filter barang kritis untuk tindakan cepat.

### C. Pelaporan
1. Ringkasan omzet: hari ini, mingguan, bulanan.
2. Statistik: jumlah transaksi, produk terjual, stok menipis.
3. Grafik tren pendapatan 7 hari.
4. Riwayat transaksi dengan detail item.
5. Preview/Ekspor/Cetak laporan (teks/clipboard; dapat dikembangkan ke PDF/DOCX).

## 6. Aturan Bisnis (Business Rules)
- Satu transaksi harus memiliki minimal 1 item.
- Qty item tidak boleh melebihi stok tersedia.
- Pembayaran Cash harus cukup (uang dibayar ≥ total).
- Produk dengan stok 0 tidak dapat ditambahkan ke keranjang.
- Role menentukan visibilitas fitur (Kasir tidak melihat Laporan, Admin tidak mengelola laporan owner).
- Semua data transaksi disimpan ke Supabase (PostgreSQL).

## 7. Knowledge Domain & Sains Data (Opsional)
- Forecasting permintaan stok (supervised learning).
- Clustering performa produk (unsupervised learning: fast/moderate/slow-moving).
- Insight otomatis dari data penjualan.

## 8. Teknologi
- Frontend: Flutter (Android/iOS/Web).
- Backend/DB/Auth: Supabase (PostgreSQL + Auth).
- Reporting/UI: fl_chart, intl, google_fonts.
- Model ai (opsional via gateway): analisis cerdas.

## 9. Output yang Diharapkan
- Transaksi terekam aman dan konsisten.
- Stok ter-update otomatis.
- Laporan memudahkan evaluasi harian/bulanan.
- Akses fitur terkontrol sesuai role.
- UI responsif untuk mobile & web.
