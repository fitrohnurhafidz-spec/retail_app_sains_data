# 🛒 Smart Retail POS — Sistem Kasir Ritel Pintar Berbasis Mobile & Cloud

Aplikasi Point of Sale (POS) lintas platform (**Android Mobile** & **Web Dashboard**) yang terintegrasi secara *real-time* dengan **Supabase**, dilengkapi prediksi stok otomatis berbasis **Machine Learning (Linear Regression)** dan asisten bisnis **Google Gemini AI**.

---

## 🔗 Tautan Akses & Deliverables

| Komponen | Tautan Akses | Keterangan |
| :--- | :--- | :--- |
| **Aplikasi Web (Dashboard)** | [https://retail-pos-app-ruddy.vercel.app](https://retail-pos-app-ruddy.vercel.app) | Dashboard Pemilik Toko, Analitik ML, & Kasir Web |
| **Aplikasi Mobile (APK)** | [Unduh APK via Google Drive](https://drive.google.com/file/d/1Wo1e9bBNtOaNSqHc5GrUwoPbdGhMKV5n/view?usp=sharing) | Aplikasi Android untuk operasional kasir & stok |
| **Repository GitHub** | [fitrohnurhafidz-spec/retail_app_sains_data](https://github.com/fitrohnurhafidz-spec/retail_app_sains_data) | *Source code* lengkap (Flutter, SQL Schema, CI/CD) |

---

## 🔐 Akun Demo & Hak Akses (Login)

Penguji maupun dosen dapat masuk menggunakan **Google Sign-In** (sekali klik) atau menggunakan akun demo **Email & Kata Sandi** berikut:

| Peran (Role) | Email | Kata Sandi | Hak Akses Utama |
| :--- | :--- | :--- | :--- |
| **Owner (Pemilik Toko)** | `owner@test.com` | `123456` | Akses penuh: kelola master produk, atur batas stok minimum, pantau omzet, prediksi ML, & Gemini AI |
| **Admin** | `admin@test.com` | `123456` | Kelola master produk, atur batas stok minimum, pantau omzet, prediksi ML, & Gemini AI |
| **Kasir** | `kasir@test.com` | `123456` | Transaksi penjualan (POS), keranjang belanja, *checkout*, & pengurangan stok otomatis |

> **Catatan:** Jika mendaftar akun baru menggunakan tombol **Google Sign-In**, peran bawaan akan otomatis terdaftar sesuai pengaturan tabel `profiles` di Supabase.

---

## ✨ Fitur Utama

1. **Sinkronisasi Real-Time Multi-Platform (Supabase)**
   - Transaksi yang dilakukan melalui aplikasi Android (APK) langsung memperbarui stok dan laporan omzet di Web Dashboard tanpa *reload* manual.
2. **Pemisahan Hak Akses (RBAC)**
   - Antarmuka dan izin menu otomatis menyesuaikan peran pengguna (**Admin/Pemilik** vs. **Kasir**).
3. **Prediksi Stok Machine Learning (Linear Regression)**
   - Menganalisis tren penjualan harian untuk menghitung estimasi kebutuhan pembelian ulang dan menampilkan indikator status otomatis: **Aman**, **Menipis**, atau **Segera Restock**.
4. **Smart Store Assistant (Google Gemini API)**
   - Menghasilkan ringkasan performa penjualan harian dan rekomendasi strategi *restock* dalam bahasa Indonesia.
5. **Notifikasi Status Real-Time (Top Overlay Notification)**
   - Umpan balik visual instan di bagian atas layar untuk setiap aksi login, *checkout*, dan pembaruan stok.

---

## 🚀 Cara Menjalankan Aplikasi

### 1. Melalui Web Browser (Tanpa Instalasi)
1. Buka **[https://retail-pos-app-ruddy.vercel.app](https://retail-pos-app-ruddy.vercel.app)**.
2. Masuk menggunakan **Google Sign-In** atau kredensial akun demo pada tabel di atas.

### 2. Melalui Perangkat Android (APK)
1. Unduh file **`app-release.apk`** melalui tautan Google Drive di atas.
2. Instal pada perangkat Android atau emulator (aktifkan izin *Install from Unknown Sources* jika diminta).
3. Buka aplikasi dan login menggunakan akun yang sama untuk menguji sinkronisasi data *real-time* dengan versi Web.

### 3. Menjalankan Secara Lokal (Developer)
```bash
# 1. Clone repository
git clone https://github.com/fitrohnurhafidz-spec/retail_app_sains_data.git
cd retail_app_sains_data/FSD_app

# 2. Instal dependensi Flutter
flutter pub get

# 3. Jalankan di Chrome (Web) atau perangkat Android
flutter run -d chrome
```

---

## 👤 Identitas Pengembang

- **Nama:** Fitroh Nur Hafidz
- **NIM:** 25523203
- **Program Studi:** Informatika — Universitas Islam Indonesia
- **Mata Kuliah:** Fundamen Sains Data
