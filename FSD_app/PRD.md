# 📄 Product Requirement Document (PRD)

**Judul Proyek:**  
Pengembangan Prototipe Aplikasi Retail Cerdas untuk Manajemen Penjualan, Stok, dan Laporan Toko Berbasis Sains Data

**Deskripsi Singkat:**  
Aplikasi mobile berbasis Flutter yang dikembangkan menggunakan *Vibe Coding* di AntiGravity IDE. Aplikasi ini memfasilitasi pencatatan transaksi harian, pengelolaan inventaris stok, serta menyajikan pengolahan sains data cerdas (*Supervised & Unsupervised Learning*) untuk membantu pemilik toko mengambil keputusan bisnis secara presisi.

---

## 1. Arsitektur & Tech Stack
* **Frontend / Mobile App:** Flutter (dikembangkan di AntiGravity IDE, di-preview langsung pada HP / Emulator).
* **Backend & Database:** Supabase (PostgreSQL untuk simpan data produk, transaksi, user, dan log analytics).
* **AI & Machine Learning Gateway:** 9Router (Proxy lokal aman via ngrok).
* **Keamanan Akun 9Router:** 
  * Menggunakan strategi *rate-limiting* & *request debouncing* pada aplikasi agar tidak memicu kebiasaan request berlebih.
  * Pemilihan model yang efisien (misal: `gpt-4o-mini` / `gemini-flash` via 9Router) untuk mempercepat respon.

---

## 2. Fitur Utama & Integrasi Sains Data

### A. Fitur Operasional Retail (Core App)
1. **Pencatatan Penjualan (POS / Kasir Simple):**
   * Input barang belanjaan, jumlah, dan hitung total otomatis.
   * Simpan transaksi ke Supabase.
2. **Manajemen Stok Barang (Inventory):**
   * Fitur CRUD (Tambah, Edit, Hapus, Lihat) data produk.
   * Notifikasi stok menipis (*Low Stock Warning*).
3. **Laporan Operasional Toko:**
   * Ringkasan Omzet Harian, Mingguan, dan Bulanan.

---

### B. Modul Sains Data (Spesifik TA Fundamen Sains Data)

1. **Supervised Learning — *Sales & Stock Demand Forecasting***
   * **Konsep:** Memprediksi jumlah penjualan/kebutuhan stok barang untuk $N$ hari ke depan berdasarkan histori data transaksi harian.
   * **Algoritma:** *Linear Regression / Simple Moving Average*.
   * **Fungsi di App:** Menampilkan perkiraan tren permintaan produk agar stok tidak habis (*stockout prevention*).

2. **Unsupervised Learning — *Customer & Product Clustering***
   * **Konsep:** Mengelompokkan produk berdasarkan performa penjualan tanpa label awal.
   * **Algoritma:** *K-Means Clustering*.
   * **Fungsi di App:** Mengelompokkan barang menjadi 3 segmen: *Fast-Moving*, *Moderate*, dan *Slow-Moving*.

3. **AI Smart Insight (via 9Router Gateway)**
   * Menghasilkan interpretasi bahasa alami (*Natural Language Summary*) dari hasil analisis data agar pemilik toko mudah mengambil tindakan bisnis.
