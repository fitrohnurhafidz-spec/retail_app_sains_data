import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/product_model.dart';
import '../services/supabase_service.dart';

const _kPrimary = Color(0xFF1A237E);
const _kAccent = Color(0xFF00BFA5);
const _kBg = Color(0xFFF5F7FA);

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> _products = [];
  List<Product> _filtered = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchProducts();
    _searchCtrl.addListener(() {
      setState(() {
        _searchQuery = _searchCtrl.text.toLowerCase();
        _filtered = _products.where((p) =>
          p.name.toLowerCase().contains(_searchQuery) ||
          p.category.toLowerCase().contains(_searchQuery)
        ).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchProducts() async {
    setState(() => _isLoading = true);
    final list = await SupabaseService.instance.getProducts();
    setState(() {
      _products = list;
      _filtered = list;
      _isLoading = false;
    });
  }

  Color _getStockColor(StockStatus status) {
    switch (status) {
      case StockStatus.empty: return const Color(0xFFD32F2F);
      case StockStatus.low: return const Color(0xFFF57C00);
      case StockStatus.safe: return const Color(0xFF388E3C);
    }
  }

  String _getStockLabel(StockStatus status) {
    switch (status) {
      case StockStatus.empty: return 'HABIS';
      case StockStatus.low: return 'MENIPIS';
      case StockStatus.safe: return 'AMAN';
    }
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
        title: Text('Manajemen Stok',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchProducts,
          ),
        ],
      ),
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
                          hintStyle: GoogleFonts.plusJakartaSans(color: Colors.white54),
                          prefixIcon: const Icon(Icons.search, color: Colors.white70),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, color: Colors.white70),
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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6F00).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFF6F00).withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning_amber_rounded, color: Color(0xFFFFB300), size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$lowCount produk perlu perhatian (stok habis/menipis)',
                                  style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFFFFB300),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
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
                              style: GoogleFonts.plusJakartaSans(color: Colors.grey)))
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
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: _kPrimary.withValues(alpha: 0.07),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(item.category,
                                                      style: GoogleFonts.plusJakartaSans(
                                                          fontSize: 10, color: _kPrimary, fontWeight: FontWeight.w600)),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(_fmt.format(item.price),
                                                    style: GoogleFonts.plusJakartaSans(
                                                        fontSize: 12, color: Colors.grey.shade600)),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Stok & label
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
                                                  fontSize: 9, color: Colors.grey.shade400)),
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