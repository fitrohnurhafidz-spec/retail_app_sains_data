import 'package:flutter/material';
import '../models/product_model.dart';
import '../services/supabase_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> products = [];

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    final list = await SupabaseService.instance.getProducts();
    setState(() {
      products = list;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Stok (Inventory)'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        itemCount: products.length,
        itemBuilder: (context, index) {
          final item = products[index];
          final isLowStock = item.stock <= item.minStock;

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isLowStock ? Colors.red.shade100 : Colors.green.shade100,
                child: Icon(
                  isLowStock ? Icons.warning : Icons.inventory,
                  color: isLowStock ? Colors.red : Colors.green,
                ),
              ),
              title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Kategori: ${item.category} | Min. Stok: ${item.minStock}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${item.stock} unit',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isLowStock ? Colors.red : Colors.black,
                    ),
                  ),
                  if (isLowStock)
                    const Text('Stok Tipis!', style: TextStyle(color: Colors.red, fontSize: 10)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
