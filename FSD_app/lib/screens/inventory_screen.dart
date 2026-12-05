import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/product_model.dart';
import '../services/supabase_service.dart';
import '../services/data_science_service.dart';
import '../widgets/top_notification.dart';

const _kPrimary = Color(0xFF0277BD);
const _kAccent = Color(0xFF01579B);
const _kBg = Color(0xFFF4F9FF);

class InventoryScreen extends StatefulWidget {
  final String role;
  const InventoryScreen({super.key, this.role = 'kasir'});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> _products = [];
  List<Product> _filtered = [];
  bool _isLoading = true;
  bool _criticalFilter = false;
  Map<String, String> _clusterByProduct = {};
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _searchCtrl = TextEditingController();
  StreamSubscription<List<Product>>? _productsSub;

  bool get _canManage => widget.role == 'admin' || widget.role == 'owner';

  @override
  void initState() {
    super.initState();
    _fetchProducts();
    _subscribeProducts();
    _loadClusters();
    _searchCtrl.addListener(_applyInventoryFilters);
  }

  void _subscribeProducts() {
    _productsSub = SupabaseService.instance.watchProducts().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _products = list;
          _isLoading = false;
        });
        _applyInventoryFilters();
      },
      onError: (_) {
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  Future<void> _loadClusters() async {
    final perf = await SupabaseService.instance.getProductPerformance();
    if (!mounted) return;
    final clusters = DataScienceService.clusterProductsKMeans(perf);
    final map = <String, String>{};
    clusters.forEach((label, items) {
      for (final it in items) {
        final id = (it['product_id'] ?? '').toString();
        if (id.isNotEmpty) map[id] = label;
      }
    });
    setState(() => _clusterByProduct = map);
  }

  @override
  void dispose() {
    _productsSub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _applyInventoryFilters() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = _products.where((p) {
        final matchQuery = q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q);
        final matchCritical =
            !_criticalFilter || p.stockStatus != StockStatus.safe;
        return matchQuery && matchCritical;
      }).toList();
    });
  }

  Future<void> _fetchProducts() async {
    setState(() => _isLoading = true);
    final list = await SupabaseService.instance.getProducts();
    setState(() {
      _products = list;
      _isLoading = false;
    });
    _applyInventoryFilters();
  }

  Color _getStockColor(StockStatus status) {
    switch (status) {
      case StockStatus.empty:
        return const Color(0xFFB71C1C);
      case StockStatus.low:
        return const Color(0xFFE65100);
      case StockStatus.safe:
        return const Color(0xFF1B5E20);
    }
  }

  String _getStockLabel(StockStatus status) {
    switch (status) {
      case StockStatus.empty:
        return 'Segera Restock';
      case StockStatus.low:
        return 'Menipis';
      case StockStatus.safe:
        return 'Aman';
    }
  }

  Color _clusterColor(String cluster) {
    switch (cluster) {
      case 'Fast-Moving':
        return const Color(0xFF1B5E20);
      case 'Moderate-Moving':
        return const Color(0xFFBF360C);
      default:
        return const Color(0xFFB71C1C);
    }
  }

  Future<void> _showAddProductDialog() async {
    await _showProductDialog(null);
  }

  Future<void> _showProductDialog(Product? existing) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final categoryCtrl = TextEditingController(text: existing?.category ?? '');
    final priceCtrl = TextEditingController(text: existing?.price.toStringAsFixed(0) ?? '');
    final stockCtrl = TextEditingController(text: existing?.stock.toString() ?? '');
    final minStockCtrl = TextEditingController(text: existing?.minStock.toString() ?? '5');
    final skuCtrl = TextEditingController(text: existing?.sku ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(existing == null ? 'Tambah Produk Baru' : 'Edit Produk',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogField(nameCtrl, 'Nama Barang'),
              _dialogField(categoryCtrl, 'Kategori'),
              _dialogField(priceCtrl, 'Harga', keyboardType: TextInputType.number),
              _dialogField(stockCtrl, 'Stok', keyboardType: TextInputType.number),
              _dialogField(minStockCtrl, 'Stok Minimum', keyboardType: TextInputType.number),
              _dialogField(skuCtrl, 'SKU (opsional)'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? 'Tambah' : 'Simpan'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;

    final productName = nameCtrl.text.trim();
    if (productName.isEmpty) {
      TopNotification.show(
        context,
        'Nama barang wajib diisi',
        TopNotificationType.warning,
      );
      return;
    }

    final parsedMinStock = (int.tryParse(minStockCtrl.text) ?? 5).clamp(0, 100000);
    final parsedStock = (int.tryParse(stockCtrl.text) ?? 0).clamp(0, 100000);

    final product = Product(
      id: existing?.id ?? '',
      name: productName,
      category: categoryCtrl.text.trim().isEmpty ? 'Umum' : categoryCtrl.text.trim(),
      price: (double.tryParse(priceCtrl.text) ?? 0).clamp(0, double.infinity),
      stock: parsedStock,
      minStock: parsedMinStock,
      sku: skuCtrl.text.trim().isEmpty ? null : skuCtrl.text.trim(),
    );

    final ok = existing == null
        ? await SupabaseService.instance.createProduct(product)
        : await SupabaseService.instance.updateProduct(product);
    if (!mounted) return;
    if (ok) {
      TopNotification.show(
        context,
        existing == null ? 'Produk ditambahkan' : 'Produk diperbarui',
        TopNotificationType.success,
      );
      await _fetchProducts();
    } else {
      TopNotification.show(
        context,
        'Gagal menyimpan produk',
        TopNotificationType.error,
      );
    }
  }

  Future<void> _restockProduct(Product item) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Restock ${item.name}',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Stok saat ini: ${item.stock} unit',
                style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade700)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Jumlah tambah',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restock')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final add = int.tryParse(ctrl.text) ?? 0;
    if (add <= 0) {
      TopNotification.show(
        context,
        'Jumlah harus lebih dari 0',
        TopNotificationType.warning,
      );
      return;
    }
    final success = await SupabaseService.instance.updateProduct(
      item.copyWith(stock: item.stock + add),
    );
    if (!mounted) return;
    if (success) {
      TopNotification.show(
        context,
        'Stok berhasil ditambahkan',
        TopNotificationType.success,
      );
      await _fetchProducts();
    } else {
      TopNotification.show(
        context,
        'Gagal restock',
        TopNotificationType.error,
      );
    }
  }

  Future<void> _deleteProduct(Product item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Hapus Produk?',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Text('Hapus "${item.name}" dari database?',
            style: GoogleFonts.plusJakartaSans()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await SupabaseService.instance.deleteProduct(item.id);
    if (!mounted) return;
    if (ok) {
      TopNotification.show(
        context,
        'Produk dihapus',
        TopNotificationType.success,
      );
      await _fetchProducts();
    } else {
      TopNotification.show(
        context,
        'Gagal menghapus produk',
        TopNotificationType.error,
      );
    }
  }

  Widget _dialogField(TextEditingController ctrl, String label,
      {TextInputType keyboardType = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lowCount = _products.where((p) => p.stockStatus != StockStatus.safe).length;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Flexible(
              child: Text('Manajemen Stok',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _canManage ? 'Admin' : 'Kasir (Lihat)',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_canManage)
            IconButton(
              icon: const Icon(Icons.add_rounded),
              tooltip: 'Tambah Produk Baru',
              onPressed: _showAddProductDialog,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchProducts,
          ),
        ],
      ),
      floatingActionButton: _canManage
          ? FloatingActionButton.extended(
              onPressed: _showAddProductDialog,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Produk'),
              backgroundColor: _kAccent,
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _kAccent))
          : Column(
              children: [
                // Search & summary banner
                Container(
                  color: _kPrimary,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      // Search bar
                      TextField(
                        controller: _searchCtrl,
                        style: GoogleFonts.plusJakartaSans(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Cari produk atau kategori...',
                          hintStyle: GoogleFonts.plusJakartaSans(color: Colors.white),
                          prefixIcon: const Icon(Icons.search, color: Colors.white),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, color: Colors.white),
                                  onPressed: () => _searchCtrl.clear())
                              : null,
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.15),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                      if (lowCount > 0) ...[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () {
                            setState(() => _criticalFilter = !_criticalFilter);
                            _applyInventoryFilters();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: _criticalFilter
                                  ? const Color(0xFFFF6F00).withValues(alpha: 0.35)
                                  : const Color(0xFFFF6F00).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFF6F00).withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: Color(0xFFFFD54F), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _criticalFilter
                                        ? 'Menampilkan $lowCount produk kritis (ketuk untuk reset)'
                                        : '$lowCount produk perlu perhatian (ketuk untuk filter)',
                                    style: GoogleFonts.plusJakartaSans(
                                        color: const Color(0xFFFFD54F),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Product list
                Expanded(
                  child: _filtered.isEmpty
                      ? Center(
                          child: Text('Tidak ada produk ditemukan',
                              style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade700)))
                      : RefreshIndicator(
                          onRefresh: _fetchProducts,
                          color: _kAccent,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = _filtered[index];
                              final status = item.stockStatus;
                              final stockColor = _getStockColor(status);

                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      // Indikator stok
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: stockColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          status == StockStatus.safe
                                              ? Icons.inventory_2_rounded
                                              : status == StockStatus.low
                                                  ? Icons.warning_amber_rounded
                                                  : Icons.remove_circle_rounded,
                                          color: stockColor,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),

                                      // Info produk
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(item.name,
                                                style: GoogleFonts.plusJakartaSans(
                                                    fontWeight: FontWeight.w700, fontSize: 14)),
                                            const SizedBox(height: 2),
                                            Wrap(
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              spacing: 8,
                                              runSpacing: 4,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: _kPrimary.withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(item.category,
                                                      style: GoogleFonts.plusJakartaSans(
                                                          fontSize: 11, color: _kPrimary, fontWeight: FontWeight.w700)),
                                                ),
                                                Text(_fmt.format(item.price),
                                                    style: GoogleFonts.plusJakartaSans(
                                                        fontSize: 12, color: Colors.grey.shade700)),
                                                if (_clusterByProduct.containsKey(item.id))
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: _clusterColor(_clusterByProduct[item.id]!).withValues(alpha: 0.14),
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                    child: Text(_clusterByProduct[item.id]!,
                                                        style: GoogleFonts.plusJakartaSans(
                                                            fontSize: 10,
                                                            color: _clusterColor(_clusterByProduct[item.id]!),
                                                            fontWeight: FontWeight.w700)),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Stok & label + aksi
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text('${item.stock} unit',
                                                  style: GoogleFonts.plusJakartaSans(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w800,
                                                      color: stockColor)),
                                              const SizedBox(height: 3),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: stockColor.withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(_getStockLabel(status),
                                                    style: GoogleFonts.plusJakartaSans(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w700,
                                                        color: stockColor)),
                                              ),
                                              const SizedBox(height: 2),
                                              Text('Min: ${item.minStock}',
                                                  style: GoogleFonts.plusJakartaSans(
                                                      fontSize: 10, color: Colors.grey.shade700)),
                                            ],
                                          ),
                                          if (_canManage) ...[
                                            const SizedBox(width: 4),
                                            PopupMenuButton<String>(
                                              icon: const Icon(Icons.more_vert, size: 20),
                                              onSelected: (value) {
                                                if (value == 'restock') {
                                                  _restockProduct(item);
                                                } else if (value == 'edit') {
                                                  _showProductDialog(item);
                                                } else if (value == 'delete') {
                                                  _deleteProduct(item);
                                                }
                                              },
                                              itemBuilder: (_) => const [
                                                PopupMenuItem<String>(
                                                    value: 'restock',
                                                    child: Text('Restock (+)')),
                                                PopupMenuItem<String>(
                                                    value: 'edit', child: Text('Edit')),
                                                PopupMenuItem<String>(
                                                    value: 'delete', child: Text('Hapus')),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}