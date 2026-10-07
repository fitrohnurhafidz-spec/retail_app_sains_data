import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product_model.dart';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();
  SupabaseService._internal();

  static const String supabaseUrl = 'https://nnndofmmmdgpijbzrzjq.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_O1HG6HTe_4lglVC9IiqBBw_hVlWPzcf';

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

  // ─────────────────── TRANSACTIONS ───────────────────

  /// Simpan transaksi & kurangi stok secara langsung (tanpa RPC)
  Future<bool> saveTransaction({
    required double totalAmount,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      // 1. Insert header transaksi
      final tx = await client
          .from('transactions')
          .insert({
            'total_amount': totalAmount,
            'payment_method': paymentMethod,
          })
          .select()
          .single();

      // 2. Insert detail items & kurangi stok
      for (final item in items) {
        await client.from('transaction_details').insert({
          'transaction_id': tx['id'],
          'product_id': item['product_id'],
          'product_name': item['product_name'],
          'quantity': item['quantity'],
          'subtotal': item['subtotal'],
        });

        // Kurangi stok langsung (decrement via RPC, fallback ke update manual)
        try {
          await client.rpc('decrement_stock', params: {
            'row_id': item['product_id'],
            'count': item['quantity'],
          });
        } catch (_) {
          // Fallback: baca stok saat ini lalu kurangi
          final prod = await client
              .from('products')
              .select('stock')
              .eq('id', item['product_id'])
              .single();
          final currentStock = (prod['stock'] as int);
          final newStock = (currentStock - (item['quantity'] as int)).clamp(0, 999999);
          await client
              .from('products')
              .update({'stock': newStock})
              .eq('id', item['product_id']);
        }
      }
      return true;
    } catch (e) {
      return false;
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
      final rows = await client
          .from('products')
          .select('stock, min_stock')
          .lt('stock', 5);
      return (rows as List).length;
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
}


