import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product_model.dart';

class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();
  SupabaseService._internal();

  // Masukkan URL dan Anon Key Supabase Anda di sini
  static const String supabaseUrl = 'https://nnndofmmmdgpijbzrzjq.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_O1HG6HTe_4lglVC9IiqBBw_hVlWPzcf';

  SupabaseClient? _client;

  Future<void> init() async {
    if (_client == null) {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );
      _client = Supabase.instance.client;
    }
  }

  SupabaseClient get client {
    return _client ?? Supabase.instance.client;
  }

  // Fetch semua produk
  Future<List<Product>> getProducts() async {
    try {
      final response = await client.from('products').select().order('name');
      return (response as List).map((data) => Product.fromJson(data)).toList();
    } catch (e) {
      // Return data lokal jika belum konek Supabase
      return [
        Product(id: '1', name: 'Minyak Goreng 2L', category: 'Sembako', price: 34000, stock: 25, minStock: 5),
        Product(id: '2', name: 'Beras Premium 5kg', category: 'Sembako', price: 72000, stock: 15, minStock: 3),
        Product(id: '3', name: 'Gula Pasir 1kg', category: 'Sembako', price: 17000, stock: 40, minStock: 10),
        Product(id: '4', name: 'Kopi Saset Isi 10', category: 'Minuman', price: 15500, stock: 4, minStock: 10),
      ];
    }
  }

  // Simpan Transaksi Penjualan
  Future<bool> saveTransaction(double totalAmount, List<Map<String, dynamic>> items) async {
    try {
      final tx = await client.from('transactions').insert({
        'total_amount': totalAmount,
        'payment_method': 'Cash',
      }).select().single();

      for (var item in items) {
        await client.from('transaction_details').insert({
          'transaction_id': tx['id'],
          'product_id': item['product_id'],
          'product_name': item['product_name'],
          'quantity': item['quantity'],
          'subtotal': item['subtotal'],
        });
        
        // Update stok
        await client.rpc('decrement_stock', params: {
          'row_id': item['product_id'],
          'count': item['quantity'],
        });
      }
      return true;
    } catch (e) {
      return false;
    }
  }
}
