import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/product_model.dart';
import '../services/supabase_service.dart';
import '../services/data_science_service.dart';
import '../widgets/top_notification.dart';

// ─── Tema Warna POS ───────────────────────────────────────────────────────────
const _kPrimary = Color(0xFF0277BD); // light blue 800
const _kAccent = Color(0xFF01579B); // light blue 900 (contrast text)
const _kBg = Color(0xFFF4F9FF); // biru sangat soft
const _kCard = Colors.white;

class POSScreen extends StatefulWidget {
  const POSScreen({super.key});

  @override
  State<POSScreen> createState() => _POSScreenState();
}

class _POSScreenState extends State<POSScreen> {
  // ── State ───────────────────────────────────────────────────────────────────
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  // ignore: prefer_final_fields
  Map<String, int> _cart = {}; // productId → qty
  bool _isLoading = true;
  bool _isProcessing = false;

  final _searchCtrl = TextEditingController();
  final _paymentCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _currencyFmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  String _selectedPaymentMethod = 'Cash';
  final List<String> _paymentMethods = ['Cash', 'QRIS', 'Debit', 'Transfer'];

  // Filter kategori
  String _selectedCategory = 'Semua';

  // Cross-selling (market basket)
  Map<String, List<String>> _txGroups = {};

  // Realtime
  StreamSubscription<List<Product>>? _productsSub;

  // ── Init ────────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadProducts();
    _subscribeProducts();
    _loadAssociations();
    _searchCtrl.addListener(_applyFilters);
  }

  void _subscribeProducts() {
    _productsSub = SupabaseService.instance.watchProducts().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _allProducts = list;
          _isLoading = false;
          // Rekonsiliasi keranjang jika stok berubah / produk dihapus.
          final byId = {for (final p in list) p.id: p};
          final ids = _cart.keys.toList();
          for (final id in ids) {
            final p = byId[id];
            if (p == null || p.stock <= 0) {
              _cart.remove(id);
            } else if ((_cart[id] ?? 0) > p.stock) {
              _cart[id] = p.stock;
            }
          }
        });
        _applyFilters();
      },
      onError: (_) {
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  @override
  void dispose() {
    _productsSub?.cancel();
    _searchCtrl.dispose();
    _paymentCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Data Loading ────────────────────────────────────────────────────────────
  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final list = await SupabaseService.instance.getProducts();
      setState(() {
        _allProducts = list;
        _isLoading = false;
      });
      _applyFilters();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      TopNotification.show(
        context,
        'Gagal memuat produk. Menggunakan data lokal.',
        TopNotificationType.warning,
      );
    }
  }

  Future<void> _loadAssociations() async {
    final groups = await SupabaseService.instance.getTransactionItemGroups();
    if (!mounted) return;
    setState(() => _txGroups = groups);
  }

  // ── Search & Filter Kategori ────────────────────────────────────────────────
  void _applyFilters() {
    final q = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredProducts = _allProducts.where((p) {
        final matchQuery = q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            (p.sku?.toLowerCase().contains(q) ?? false) ||
            p.id.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q);
        final matchCategory =
            _selectedCategory == 'Semua' || p.category == _selectedCategory;
        return matchQuery && matchCategory;
      }).toList();
    });
  }

  List<String> get _categories {
    final cats = _allProducts.map((p) => p.category).toSet().toList()..sort();
    return ['Semua', ...cats];
  }

  void _selectCategory(String cat) {
    _selectedCategory = cat;
    _applyFilters();
  }

  void _onSearchSubmit(String value) {
    final q = value.trim().toLowerCase();
    if (q.isEmpty) return;
    // Cari exact match SKU/ID dulu, lalu fallback ke nama
    Product? match;
    match = _allProducts.firstWhere(
      (p) => p.sku?.toLowerCase() == q || p.id.toLowerCase() == q,
      orElse: () => Product(id: '', name: '', category: '', price: 0, stock: 0, minStock: 0),
    );
    if (match.id.isEmpty) {
      // Cari by nama (pertama yang cocok)
      final byName = _allProducts.where((p) => p.name.toLowerCase().contains(q)).toList();
      if (byName.isNotEmpty) match = byName.first;
    }
    if (match.id.isNotEmpty) {
      _addToCart(match);
      _searchCtrl.clear();
    }
  }

  // ── Cart Logic ──────────────────────────────────────────────────────────────
  void _addToCart(Product product) {
    final currentQty = _cart[product.id] ?? 0;
    if (currentQty >= product.stock) {
      TopNotification.show(
        context,
        'Stok ${product.name} tidak mencukupi! (Tersisa ${product.stock})',
        TopNotificationType.warning,
      );
      return;
    }
    setState(() => _cart[product.id] = currentQty + 1);
    _showCrossSellSuggestion(product);
  }

  void _showCrossSellSuggestion(Product product) {
    if (_txGroups.isEmpty) return;
    final recs = DataScienceService.crossSellRecommendations(_txGroups, product.id);
    if (recs.isEmpty) return;
    Product? rec;
    for (final id in recs) {
      try {
        rec = _allProducts.firstWhere((p) => p.id == id);
        break;
      } catch (_) {}
    }
    if (rec == null) return;
    final recommended = rec;
    TopNotification.show(
      context,
      'Saran cross-sell: ${recommended.name}',
      TopNotificationType.warning,
      duration: const Duration(seconds: 3),
      actionLabel: 'Tambah',
      onAction: () => _addToCart(recommended),
    );
  }

  void _decreaseFromCart(Product product) {
    final currentQty = _cart[product.id] ?? 0;
    setState(() {
      if (currentQty <= 1) {
        _cart.remove(product.id);
      } else {
        _cart[product.id] = currentQty - 1;
      }
    });
  }

  void _clearCart() => setState(() => _cart.clear());


  double get _totalPrice {
    double total = 0;
    _cart.forEach((productId, qty) {
      final prod = _allProducts.firstWhere((p) => p.id == productId,
          orElse: () => Product(id: '', name: '', category: '', price: 0, stock: 0, minStock: 0));
      total += prod.price * qty;
    });
    return total;
  }

  double get _changeAmount {
    final paid = double.tryParse(_paymentCtrl.text.replaceAll('.', '').replaceAll(',', '')) ?? 0;
    return (paid - _totalPrice).clamp(0, double.infinity);
  }

  List<Map<String, dynamic>> get _cartItems {
    final items = <Map<String, dynamic>>[];
    _cart.forEach((productId, qty) {
      final prod = _allProducts.firstWhere((p) => p.id == productId,
          orElse: () => Product(id: '', name: '', category: '', price: 0, stock: 0, minStock: 0));
      if (prod.id.isNotEmpty) {
        items.add({
          'product_id': productId,
          'product_name': prod.name,
          'quantity': qty,
          'subtotal': prod.price * qty,
        });
      }
    });
    return items;
  }

  // ── Checkout ────────────────────────────────────────────────────────────────
  Future<void> _processCheckout() async {
    if (_cart.isEmpty) return;

    // Validasi pembayaran cash
    if (_selectedPaymentMethod == 'Cash') {
      final paid = double.tryParse(_paymentCtrl.text.replaceAll('.', '').replaceAll(',', '')) ?? 0;
      if (paid < _totalPrice) {
        TopNotification.show(
          context,
          'Jumlah uang yang dibayar kurang!',
          TopNotificationType.warning,
        );
        return;
      }
    }

    setState(() => _isProcessing = true);

    try {
      final result = await SupabaseService.instance.saveTransaction(
        totalAmount: _totalPrice,
        paymentMethod: _selectedPaymentMethod,
        items: _cartItems,
      );

      if (!mounted) return;
      if (result.success) {
        // Stok adalah source of truth database. process_sale sudah memotong
        // stok di database; watchProducts() akan memperbarui UI otomatis.
        _clearCart();
        _paymentCtrl.clear();
        TopNotification.show(
          context,
          'Transaksi berhasil & stok produk diperbarui!',
          TopNotificationType.success,
        );
      } else {
        TopNotification.show(
          context,
          result.error ?? 'Transaksi gagal. Periksa koneksi.',
          TopNotificationType.error,
        );
      }
    } catch (e) {
      if (mounted) {
        TopNotification.show(
          context,
          'Error: ${e.toString()}',
          TopNotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _kAccent))
          : LayoutBuilder(
              builder: (context, constraints) {
                // Split-screen jika layar cukup lebar (tablet/desktop) atau stacked
                if (constraints.maxWidth >= 720) {
                  return Row(
                    children: [
                      Expanded(flex: 3, child: _buildProductPanel()),
                      const VerticalDivider(width: 1),
                      SizedBox(width: 340, child: _buildCartPanel()),
                    ],
                  );
                }
                // Mobile: bottom sheet cart
                return Stack(
                  children: [
                    _buildProductPanel(),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: _buildMobileCartBar(),
                    ),
                  ],
                );
              },
            ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kPrimary,
      foregroundColor: Colors.white,
      elevation: 0,
      title: Text('Kasir / POS',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout_rounded),
          tooltip: 'Keluar',
          onPressed: () async {
            await SupabaseService.instance.client.auth.signOut();
          },
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Muat ulang produk',
          onPressed: _loadProducts,
        ),
        if (_cart.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded),
            tooltip: 'Kosongkan keranjang',
            onPressed: () => _showClearCartDialog(),
          ),
      ],
    );
  }

  // ── LEFT PANEL: Product Search & Catalog ─────────────────────────────────────
  Widget _buildProductPanel() {
    return Column(
      children: [
        _buildSearchBar(),
        _buildCategoryFilter(),
        Expanded(child: _buildProductGrid()),
      ],
    );
  }

  Widget _buildCategoryFilter() {
    return Container(
      color: _kPrimary,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final cat = _categories[index];
            final selected = _selectedCategory == cat;
            return ChoiceChip(
              label: Text(
                cat,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              selected: selected,
              showCheckmark: false,
              onSelected: (_) => _selectCategory(cat),
              selectedColor: _kAccent,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              padding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF01579B), Color(0xFF0277BD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: TextField(
        controller: _searchCtrl,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onSubmitted: _onSearchSubmit,
        style: GoogleFonts.plusJakartaSans(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'Cari nama / kode barang lalu tekan Enter...',
          hintStyle: GoogleFonts.plusJakartaSans(color: Colors.white),
          prefixIcon: const Icon(Icons.search, color: Colors.white),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () {
                    _searchCtrl.clear();
                    _searchFocus.requestFocus();
                  })
              : null,
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.22),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildProductGrid() {
    if (_filteredProducts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded, size: 64, color: Colors.black26),
            const SizedBox(height: 12),
            Text('Produk tidak ditemukan',
                style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade800)),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisExtent: 130,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _filteredProducts.length,
      itemBuilder: (context, index) => _buildProductCard(_filteredProducts[index]),
    );
  }

  Widget _buildProductCard(Product product) {
    final qtyInCart = _cart[product.id] ?? 0;
    final status = product.stockStatus;
    final Color stockColor;
    final String stockLabel;

    switch (status) {
      case StockStatus.empty:
        stockColor = const Color(0xFFB71C1C);
        stockLabel = 'Habis';
        break;
      case StockStatus.low:
        stockColor = const Color(0xFFBF360C);
        stockLabel = 'Tipis (${product.stock})';
        break;
      case StockStatus.safe:
        stockColor = const Color(0xFF1B5E20);
        stockLabel = '${product.stock} unit';
    }

    return GestureDetector(
      onTap: status == StockStatus.empty ? null : () => _addToCart(product),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(14),
          border: qtyInCart > 0
              ? Border.all(color: _kAccent, width: 2)
              : Border.all(color: Colors.transparent),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Kategori chip
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _kPrimary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      product.category,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10, color: _kPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    _currencyFmt.format(product.price),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _kPrimary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                            color: stockColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        stockLabel,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10, color: stockColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Qty Badge
            if (qtyInCart > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: _kAccent,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$qtyInCart',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            // Overlay habis
            if (status == StockStatus.empty)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text('HABIS',
                        style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFFB71C1C),
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            letterSpacing: 2)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── RIGHT PANEL: Cart ────────────────────────────────────────────────────────
  Widget _buildCartPanel() {
    return Container(
      color: _kCard,
      child: Column(
        children: [
          _buildCartHeader(),
          Expanded(child: _buildCartItemList()),
          _buildCartFooter(),
        ],
      ),
    );
  }

  Widget _buildCartHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: _kPrimary,
      ),
      child: Row(
        children: [
          const Icon(Icons.shopping_cart_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text('Keranjang',
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          const Spacer(),
          if (_cart.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _kAccent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_cart.values.fold(0, (s, v) => s + v)} item',
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCartItemList() {
    if (_cart.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_cart_outlined,
                size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 10),
            Text('Keranjang kosong',
                style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade700)),
            const SizedBox(height: 4),
            Text('Ketuk produk untuk menambahkan',
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.grey.shade700, fontSize: 12)),
          ],
        ),
      );
    }

    final cartProducts = _allProducts.where((p) => _cart.containsKey(p.id)).toList();

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: cartProducts.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final product = cartProducts[index];
        final qty = _cart[product.id]!;
        return ListTile(
          dense: true,
          title: Text(
            product.name,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            _currencyFmt.format(product.price),
            style: GoogleFonts.plusJakartaSans(fontSize: 12, color: Colors.grey.shade700),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Minus
              _circleButton(
                icon: Icons.remove,
                color: const Color(0xFFB71C1C),
                onTap: () => _decreaseFromCart(product),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('$qty',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 14)),
              ),
              // Plus
              _circleButton(
                icon: Icons.add,
                color: _kAccent,
                onTap: () => _addToCart(product),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _circleButton(
      {required IconData icon,
      required Color color,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, size: 16, color: color),
      ),
    );
  }

  Widget _buildCartFooter() {
    final paid = double.tryParse(
            _paymentCtrl.text.replaceAll('.', '').replaceAll(',', '')) ??
        0;
    final change = _changeAmount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kCard,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, -4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Payment method
          Row(
            children: _paymentMethods
                .map((m) => Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedPaymentMethod = m),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: _selectedPaymentMethod == m
                                ? _kPrimary
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              m,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _selectedPaymentMethod == m
                                    ? Colors.white
                                    : Colors.black54,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),

          // Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total',
                  style: GoogleFonts.plusJakartaSans(
                      color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
              Text(
                _currencyFmt.format(_totalPrice),
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 20, fontWeight: FontWeight.w800, color: _kPrimary),
              ),
            ],
          ),

          // Input Bayar (hanya Cash)
          if (_selectedPaymentMethod == 'Cash') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _paymentCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Uang Dibayar',
                labelStyle: GoogleFonts.plusJakartaSans(fontSize: 13),
                prefixText: 'Rp ',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _kAccent, width: 2),
                ),
              ),
            ),
            if (paid > 0) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Kembalian',
                      style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade600)),
                  Text(
                    _currencyFmt.format(change),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: change >= 0
                            ? const Color(0xFF388E3C)
                            : const Color(0xFFB71C1C)),
                  ),
                ],
              ),
            ],
          ],

          const SizedBox(height: 14),
          // Checkout Button
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _cart.isEmpty ? Colors.grey : _kAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 15, fontWeight: FontWeight.w700),
            ),
            icon: _isProcessing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.check_circle_rounded),
            label: Text(_isProcessing ? 'Memproses...' : 'Proses Transaksi'),
            onPressed: _cart.isEmpty || _isProcessing ? null : _processCheckout,
          ),
        ],
      ),
    );
  }

  // ── MOBILE: Bottom Cart Bar ───────────────────────────────────────────────────
  Widget _buildMobileCartBar() {
    if (_cart.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      onTap: () => _showMobileCartSheet(),
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: _kPrimary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: _kPrimary.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 4))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: _kAccent, borderRadius: BorderRadius.circular(8)),
              child: Text(
                '${_cart.values.fold(0, (s, v) => s + v)}',
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Text('Lihat Keranjang',
                style: GoogleFonts.plusJakartaSans(
                    color: Colors.white, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(
              _currencyFmt.format(_totalPrice),
              style: GoogleFonts.plusJakartaSans(
                  color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  void _showMobileCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (ctx, ctrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: _buildCartPanel(),
        ),
      ),
    );
  }

  // ── Clear Cart Confirm ─────────────────────────────────────────────────────
  void _showClearCartDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Kosongkan Keranjang?',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Text('Semua item akan dihapus dari keranjang.',
            style: GoogleFonts.plusJakartaSans()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Batal', style: GoogleFonts.plusJakartaSans())),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
            onPressed: () {
              _clearCart();
              Navigator.pop(context);
            },
            child: Text('Kosongkan', style: GoogleFonts.plusJakartaSans()),
          ),
        ],
      ),
    );
  }
}


