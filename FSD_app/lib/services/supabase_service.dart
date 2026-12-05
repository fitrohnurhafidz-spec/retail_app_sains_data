import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product_model.dart';

/// Hasil checkout agar UI bisa menampilkan pesan error yang spesifik.
class CheckoutResult {
  final bool success;
  final String? error;

  const CheckoutResult._({required this.success, this.error});
  const CheckoutResult.success() : this._(success: true);
  const CheckoutResult.failure(String message)
      : this._(success: false, error: message);
}

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();
  SupabaseService._internal();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://nnndofmmmdgpijbzrzjq.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_O1HG6HTe_4lglVC9IiqBBw_hVlWPzcf',
  );

  SupabaseClient? _client;

  Future<void> init() async {
    if (_client == null) {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey, // ignore: deprecated_member_use
      );
      _client = Supabase.instance.client;
    }
  }

  SupabaseClient get client => _client ?? Supabase.instance.client;

  // ─────────────────── AUTH / ROLE ───────────────────
  User? get currentUser => client.auth.currentUser;

  /// Role disimpan di user metadata (default 'kasir')
  String get currentUserRole {
    final user = currentUser;
    if (user == null) return 'kasir';
    final meta = user.userMetadata ?? {};
    final appMeta = user.appMetadata;
    String? role;
    if (meta['role'] is String) role = meta['role'] as String;
    if (role == null && appMeta['role'] is String) role = appMeta['role'] as String;
    if (role == 'owner' || role == 'admin' || role == 'kasir') return role!;
    return 'kasir';
  }

  /// Sinkronisasi role dari tabel `profiles` (termasuk user Google Sign-In).
  Future<String> fetchCurrentUserRole() async {
    final user = currentUser;
    if (user == null) return 'kasir';
    final fallback = currentUserRole;
    try {
      final row = await client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();
      if (row != null && row['role'] is String) {
        final role = row['role'] as String;
        if (role == 'owner' || role == 'admin' || role == 'kasir') {
          return role;
        }
      }
      // Jika user baru (mis. Google OAuth), buat profil default jika belum ada.
      await client.from('profiles').upsert({
        'id': user.id,
        'email': user.email,
        'role': fallback,
      });
    } catch (_) {
      // Fallback ke metadata jika tabel profiles / RLS belum tersedia.
    }
    return fallback;
  }

  /// Login dengan Google OAuth melalui Supabase Auth (Web & Mobile).
  Future<bool> signInWithGoogle() async {
    return client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? Uri.base.origin : 'io.supabase.flutter://login-callback/',
    );
  }

  // ─────────────────── PRODUCTS ───────────────────

  Future<List<Product>> getProducts() async {
    try {
      final response = await client.from('products').select().order('name');
      return (response as List).map((data) => Product.fromJson(data)).toList();
    } catch (_) {
      return _localProducts();
    }
  }

  List<Product> _localProducts() => [
        Product(id: '1', name: 'Minyak Goreng 2L', category: 'Sembako', price: 34000, stock: 25, minStock: 5),
        Product(id: '2', name: 'Beras Premium 5kg', category: 'Sembako', price: 72000, stock: 15, minStock: 3),
        Product(id: '3', name: 'Gula Pasir 1kg', category: 'Sembako', price: 17000, stock: 40, minStock: 10),
        Product(id: '4', name: 'Mie Instan Goreng', category: 'Makanan', price: 3100, stock: 120, minStock: 20),
        Product(id: '5', name: 'Kopi Saset Isi 10', category: 'Minuman', price: 15500, stock: 4, minStock: 10),
        Product(id: '6', name: 'Susu UHT 1L', category: 'Minuman', price: 19500, stock: 12, minStock: 5),
      ];

  // ─────────────────── REALTIME STREAMS ───────────────────

  /// Stream produk realtime. Pastikan tabel `products` sudah masuk
  /// publication `supabase_realtime` di Supabase Dashboard.
  Stream<List<Product>> watchProducts() {
    return client
        .from('products')
        .stream(primaryKey: ['id'])
        .order('name')
        .map((rows) => rows.map((e) => Product.fromJson(e)).toList());
  }

  /// Stream header transaksi realtime.
  Stream<List<Map<String, dynamic>>> watchTransactions() {
    return client
        .from('transactions')
        .stream(primaryKey: ['id'])
        .order('created_at');
  }

  /// Stream detail transaksi realtime (untuk ringkasan unit & best seller).
  Stream<List<Map<String, dynamic>>> watchTransactionDetails() {
    return client.from('transaction_details').stream(primaryKey: ['id']);
  }

  /// Stream ringkasan laporan harian dari tabel `daily_reports`.
  Stream<List<Map<String, dynamic>>> watchDailyReports() {
    return client
        .from('daily_reports')
        .stream(primaryKey: ['id'])
        .order('date');
  }

  // ─────────────────── TRANSACTIONS ───────────────────

  /// Simpan transaksi secara ATOMIK melalui RPC PostgreSQL `process_sale`.
  ///
  /// Di dalam satu transaksi database, RPC melakukan:
  /// 1. insert header `transactions`,
  /// 2. potong `products.stock` untuk setiap item,
  /// 3. insert `transaction_details`,
  /// 4. update `daily_reports.total_units`.
  ///
  /// Jika stok kurang atau salah satu item gagal, seluruh transaksi di-rollback.
  /// Stok TIDAK dikurangi lagi di Flutter agar tidak terjadi pemotongan ganda.
  ///
  /// Tidak ada fallback insert manual: jalur checkout hanya RPC ini supaya
  /// header, detail, dan stok selalu konsisten.
  Future<CheckoutResult> saveTransaction({
    required double totalAmount,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      await client.rpc('process_sale', params: {
        'p_total_amount': totalAmount,
        'p_payment_method': paymentMethod,
        'p_items': items,
      });
      return const CheckoutResult.success();
    } on PostgrestException catch (e) {
      final message = e.message.toLowerCase();

      // RPC belum dibuat / schema cache belum memuat fungsi.
      if (e.code == 'PGRST202' ||
          e.code == '42883' ||
          message.contains('could not find the function') ||
          message.contains('function public.process_sale')) {
        return const CheckoutResult.failure(
          'Fungsi process_sale belum tersedia di Supabase. '
          'Jalankan supabase_stock_fix.sql di SQL Editor, lalu coba lagi.',
        );
      }

      // Exception dari RAISE EXCEPTION di process_sale (stok kurang, dll).
      if (message.contains('stok') ||
          message.contains('stock') ||
          message.contains('tidak mencukupi')) {
        return const CheckoutResult.failure(
          'Stok produk tidak mencukupi. Muat ulang daftar produk lalu coba lagi.',
        );
      }

      return CheckoutResult.failure('Transaksi gagal: ${e.message}');
    } catch (e) {
      return CheckoutResult.failure('Transaksi gagal: $e');
    }
  }

  // ─────────────────── REPORTS ───────────────────

  /// Ambil total omset berdasarkan rentang tanggal
  Future<double> getTotalRevenue({DateTime? from, DateTime? to}) async {
    try {
      var query = client.from('transactions').select('total_amount');
      if (from != null) query = query.gte('created_at', from.toIso8601String());
      if (to != null) query = query.lte('created_at', to.toIso8601String());
      final rows = await query;
      double total = 0;
      for (final r in rows as List) {
        total += (r['total_amount'] as num).toDouble();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Jumlah transaksi berdasarkan rentang tanggal
  Future<int> getTransactionCount({DateTime? from, DateTime? to}) async {
    try {
      var query = client.from('transactions').select('id');
      if (from != null) query = query.gte('created_at', from.toIso8601String());
      if (to != null) query = query.lte('created_at', to.toIso8601String());
      final rows = await query;
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  /// Total produk terjual (sum quantity) dalam rentang waktu
  Future<int> getTotalUnitsSold({DateTime? from, DateTime? to}) async {
    try {
      var query = client
          .from('transaction_details')
          .select('quantity, transactions!inner(created_at)');
      if (from != null) {
        query = query.gte('transactions.created_at', from.toIso8601String());
      }
      if (to != null) {
        query = query.lte('transactions.created_at', to.toIso8601String());
      }
      final rows = await query;
      int total = 0;
      for (final r in rows as List) {
        total += (r['quantity'] as int);
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Jumlah produk dengan stok menipis (< minStock)
  Future<int> getLowStockCount() async {
    try {
      final rows = await client.from('products').select('stock, min_stock');
      int count = 0;
      for (final r in rows as List) {
        final stock = (r['stock'] as num?)?.toInt() ?? 0;
        final minStock = (r['min_stock'] as num?)?.toInt() ?? 5;
        if (stock < minStock) count++;
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  /// Data pendapatan per-hari untuk 7 hari terakhir
  Future<List<Map<String, dynamic>>> getDailyRevenue7Days() async {
    try {
      final now = DateTime.now();
      final List<Map<String, dynamic>> result = [];

      for (int i = 6; i >= 0; i--) {
        final day = DateTime(now.year, now.month, now.day - i);
        final dayEnd = day.add(const Duration(days: 1));
        final rev = await getTotalRevenue(from: day, to: dayEnd);
        result.add({'day': day, 'revenue': rev});
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  /// 5 Produk paling laku (Best Seller)
  Future<List<Map<String, dynamic>>> getBestSellers({int limit = 5}) async {
    try {
      final rows = await client
          .from('transaction_details')
          .select('product_name, quantity');
      // Agregasi di client side
      final Map<String, int> totals = {};
      for (final r in rows as List) {
        final name = r['product_name'] as String;
        totals[name] = (totals[name] ?? 0) + (r['quantity'] as int);
      }
      final sorted = totals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return sorted
          .take(limit)
          .map((e) => {'product_name': e.key, 'total_qty': e.value})
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Riwayat transaksi terbaru
  /// Pendapatan per-hari untuk N hari terakhir
  Future<List<Map<String, dynamic>>> getDailyRevenue(int days) async {
    try {
      final now = DateTime.now();
      final List<Map<String, dynamic>> result = [];
      for (int i = days - 1; i >= 0; i--) {
        final day = DateTime(now.year, now.month, now.day - i);
        final dayEnd = day.add(const Duration(days: 1));
        final rev = await getTotalRevenue(from: day, to: dayEnd);
        final cnt = await getTransactionCount(from: day, to: dayEnd);
        result.add({'day': day, 'revenue': rev, 'txCount': cnt});
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  /// Agregasi performa produk (total kuantitas terjual)
  Future<List<Map<String, dynamic>>> getProductPerformance() async {
    try {
      final products = await getProducts();
      final rows = await client
          .from('transaction_details')
          .select('product_id, product_name, quantity');

      final Map<String, int> totals = {};
      for (final r in rows as List) {
        final id = (r['product_id'] ?? r['product_name'] ?? '').toString();
        totals[id] = (totals[id] ?? 0) + ((r['quantity'] as num?)?.toInt() ?? 0);
      }

      return products.map((p) {
        return {
          'product_id': p.id,
          'name': p.name,
          'category': p.category,
          'price': p.price,
          'stock': p.stock,
          'min_stock': p.minStock,
          'total_qty': totals[p.id] ?? 0,
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Riwayat penjualan harian per produk untuk N hari terakhir (untuk Regresi Linear stok).
  Future<Map<String, List<int>>> getProductDailySales({int days = 14}) async {
    final Map<String, List<int>> seriesByProduct = {};
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: days - 1));
      final rows = await client
          .from('transaction_details')
          .select('product_id, quantity, transactions!inner(created_at)')
          .gte('transactions.created_at', start.toIso8601String());

      for (final r in rows as List) {
        final productId = (r['product_id'] ?? '').toString();
        if (productId.isEmpty) continue;
        final tx = r['transactions'];
        final createdAtStr = tx is Map ? tx['created_at']?.toString() : null;
        if (createdAtStr == null) continue;
        final createdAt = DateTime.tryParse(createdAtStr)?.toLocal();
        if (createdAt == null) continue;

        final dayIndex = DateTime(createdAt.year, createdAt.month, createdAt.day)
            .difference(start)
            .inDays;
        if (dayIndex < 0 || dayIndex >= days) continue;

        final list = seriesByProduct.putIfAbsent(
          productId,
          () => List<int>.filled(days, 0),
        );
        list[dayIndex] += (r['quantity'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
      // Abaikan jika gagal mengambil riwayat detail harian
    }
    return seriesByProduct;
  }

  /// Detail transaksi yang dikelompokkan per transaksi (untuk market basket / cross-selling)
  Future<Map<String, List<String>>> getTransactionItemGroups() async {
    try {
      final rows = await client
          .from('transaction_details')
          .select('transaction_id, product_id, product_name');
      final Map<String, List<String>> groups = {};
      for (final r in rows as List) {
        final txId = (r['transaction_id'] ?? '').toString();
        final productId = (r['product_id'] ?? r['product_name'] ?? '').toString();
        if (txId.isEmpty || productId.isEmpty) continue;
        groups.putIfAbsent(txId, () => []).add(productId);
      }
      return groups;
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getTransactionHistory({int limit = 30}) async {
    try {
      final rows = await client
          .from('transactions')
          .select('id, total_amount, payment_method, created_at')
          .order('created_at', ascending: false)
          .limit(limit);

      final List<Map<String, dynamic>> result = [];
      for (final tx in rows as List) {
        final details = await client
            .from('transaction_details')
            .select('product_name, quantity, subtotal')
            .eq('transaction_id', tx['id']);
        result.add({
          ...tx,
          'items': details as List,
        });
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  // ─────────────────── PRODUCTS (CRUD) ───────────────────
  Future<bool> createProduct(Product product) async {
    try {
      await client.from('products').insert(product.toJson());
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateProduct(Product product) async {
    try {
      await client.from('products').update(product.toJson()).eq('id', product.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteProduct(String id) async {
    try {
      await client.from('products').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }
}


