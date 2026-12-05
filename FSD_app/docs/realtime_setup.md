# Panduan Realtime Supabase + Sinkronisasi Stok & Laporan

## 1. Jalankan SQL Trigger & Realtime
Buka **Supabase Dashboard → SQL Editor**, lalu jalankan file:

```
supabase_realtime.sql
```

File ini membuat:
- tabel `daily_reports`,
- trigger `trg_daily_report_on_transaction` (menambah omzet & jumlah transaksi harian),
- RPC `process_sale` untuk checkout atomik: header + detail + **potong stok** + unit harian,
- RPC `decrement_stock` untuk koreksi stok manual,
- penambahan tabel ke publication `supabase_realtime`.

`saveTransaction()` di Flutter **hanya** memanggil RPC `process_sale`.
Tidak ada fallback insert manual, sehingga header, detail, dan stok selalu
konsisten dalam satu transaksi database.

### Jika stok masih tidak berkurang
Jalankan file **`supabase_stock_fix.sql`** di SQL Editor. File ini:
- membuat ulang `process_sale` dengan `SECURITY DEFINER` + `search_path = public`,
- memotong stok langsung di dalam RPC,
- menghapus trigger stok lama `trg_stock_and_units_on_detail` agar tidak terjadi
  pemotongan ganda pada database yang pernah memakai versi sebelumnya.

Penyebab umum: trigger/RPC berjalan sebagai role `authenticated` dan terkena
RLS pada tabel `products`, sehingga `UPDATE stock` menjadi no-op tanpa error.
Dengan `SECURITY DEFINER`, RPC berjalan dengan hak owner database dan stok
tetap terpotong walaupun user kasir hanya punya akses SELECT ke `products`.

Perbaikan ini berlaku untuk transaksi berikutnya. Transaksi lama yang stoknya
sudah terlanjur tidak terpotong tidak di-backfill otomatis (agar tidak terjadi
double-count). Lakukan stok opname/koreksi manual bila diperlukan.

## 2. Enable Replication di Dashboard
**Database → Replication → supabase_realtime** → aktifkan tabel:
- `products`
- `transactions`
- `transaction_details`
- `daily_reports`

Alternatif SQL (sudah ada di file SQL):
```sql
ALTER PUBLICATION supabase_realtime ADD TABLE public.products;
ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions;
ALTER PUBLICATION supabase_realtime ADD TABLE public.transaction_details;
ALTER PUBLICATION supabase_realtime ADD TABLE public.daily_reports;
```

Pastikan **RLS SELECT policy** mengizinkan user login membaca tabel-tabel tersebut.
Realtime hanya mengirim perubahan untuk baris yang boleh dibaca user.

## 3. Stream di Flutter
`SupabaseService` menyediakan:
```dart
Stream<List<Product>> watchProducts();
Stream<List<Map<String, dynamic>>> watchTransactions();
Stream<List<Map<String, dynamic>>> watchTransactionDetails();
Stream<List<Map<String, dynamic>>> watchDailyReports();
```

Contoh StreamBuilder:
```dart
StreamBuilder<List<Map<String, dynamic>>>(
  stream: SupabaseService.instance.watchDailyReports(),
  builder: (context, snapshot) {
    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    final rows = snapshot.data!;
    return ListView(
      children: rows.map((r) => Text('${r['date']}: ${r['total_revenue']}')).toList(),
    );
  },
)
```

Contoh subscription (dipakai di POS/Analytics):
```dart
_productsSub = SupabaseService.instance.watchProducts().listen((products) {
  if (!mounted) return;
  setState(() => _allProducts = products);
});
```

## 4. Alur Sinkronisasi
1. Kasir checkout → Flutter memanggil RPC `process_sale`.
2. Di dalam satu transaksi database, RPC:
   - insert `transactions`,
   - potong `products.stock` per item (dengan validasi stok cukup),
   - insert `transaction_details`,
   - update `daily_reports.total_units`.
3. Trigger transaksi → update `daily_reports` (omzet & jumlah transaksi).
4. Jika stok kurang/salah satu item gagal → seluruh transaksi di-rollback.
5. Supabase Realtime mem-broadcast perubahan `products` & `daily_reports`.
6. Stream listener / StreamBuilder di Flutter rebuild UI:
   - stok POS & inventori,
   - riwayat transaksi,
   - ringkasan laporan harian,
   - grafik & best seller.

## 5. Catatan Mobile & Accessibility
- POS memakai breakpoint `720px`; layar kecil memakai keranjang bottom sheet.
- Tab laporan dibuat scrollable agar tidak overflow di HP.
- Warna teks pada header gradien dinaikkan kontrasnya (`white70`/`white`).
- Hint & input pada search bar menggunakan latar lebih gelap agar terbaca.
