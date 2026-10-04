# 🛒 Aplikasi Retail Cerdas - Fundamen Sains Data (TA)

Proyek aplikasi Flutter untuk Tugas Akhir Mata Kuliah **Fundamen Sains Data**.

## 🚀 Fitur Utama
1. **Kasir (POS) & Penjualan** - Pencatatan transaksi real-time terhubung ke Supabase.
2. **Manajemen Stok (Inventory)** - Pengelolaan barang & peringatan stok tipis.
3. **Supervised Learning** - Prediksi Penjualan & Permintaan Stok (Linear Regression).
4. **Unsupervised Learning** - Klasterisasi Produk (*Fast-Moving*, *Moderate*, *Slow-Moving*) menggunakan K-Means.
5. **AI Insight via 9Router** - Ringkasan otomatis dari LLM untuk pemilik toko.

## 🛠️ Cara Menggunakan di AntiGravity IDE
1. Buka AntiGravity IDE.
2. Pilih **File -> Open Folder**, lalu pilih folder proyek ini.
3. Jalankan `flutter pub get` di Terminal AntiGravity IDE.
4. Buka file `supabase_schema.sql` dan eksekusi di **SQL Editor Supabase** Anda.
5. Konfigurasi kredensial Supabase & 9Router di `lib/services/supabase_service.dart` dan `lib/services/router_ai_service.dart`.
6. Hubungkan HP Android / Emulator, lalu jalankan `flutter run`.
