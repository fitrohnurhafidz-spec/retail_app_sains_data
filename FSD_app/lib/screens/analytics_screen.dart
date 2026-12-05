import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/supabase_service.dart';
import '../services/data_science_service.dart';
import '../services/gemini_assistant_service.dart';
import '../widgets/top_notification.dart';

// ─── Warna Tema Laporan ──────────────────────────────────────────────────────
const _kPrimary = Color(0xFF0277BD);
const _kAccent = Color(0xFF01579B);
const _kBg = Color(0xFFF4F9FF);

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _dateFmt = DateFormat('dd MMM', 'id_ID');
  final _dtFmt = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

  bool _isLoading = true;

  // Metrics
  double _revenueToday = 0;
  double _revenueWeek = 0;
  double _revenueMonth = 0;
  int _txCountMonth = 0;
  int _txCountToday = 0;
  int _unitsSoldMonth = 0;
  int _lowStockCount = 0;

  // Periode laporan untuk preview/ekspor
  String _reportPeriod = 'Harian';

  // Charts
  List<Map<String, dynamic>> _dailyRevenue = [];

  // Tables
  List<Map<String, dynamic>> _bestSellers = [];
  List<Map<String, dynamic>> _txHistory = [];

  // Sains Data
  List<Map<String, dynamic>> _productPerf = [];
  List<Map<String, dynamic>> _revenue30 = [];
  Map<String, List<int>> _productDailySales = {};

  // Smart Store Assistant (Google Gemini)
  final _geminiQuestionCtrl = TextEditingController();
  GeminiInsightResult? _geminiResult;
  bool _geminiLoading = false;
  bool _hasGeminiKey = false;

  // Realtime
  StreamSubscription<List<Map<String, dynamic>>>? _txSub;
  StreamSubscription<List<Map<String, dynamic>>>? _detailsSub;
  StreamSubscription<dynamic>? _productsSub;
  Timer? _reloadTimer;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _checkGeminiKey();
    _loadAll();
    _subscribeRealtime();
  }

  Future<void> _checkGeminiKey() async {
    final hasKey = await GeminiAssistantService.hasApiKey();
    if (mounted) setState(() => _hasGeminiKey = hasKey);
  }

  void _subscribeRealtime() {
    _txSub = SupabaseService.instance
        .watchTransactions()
        .listen((_) => _scheduleReload());
    _detailsSub = SupabaseService.instance
        .watchTransactionDetails()
        .listen((_) => _scheduleReload());
    _productsSub = SupabaseService.instance
        .watchProducts()
        .listen((_) => _scheduleReload());
  }

  void _scheduleReload() {
    _reloadTimer?.cancel();
    _reloadTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _loadAll(showLoading: false);
    });
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();
    _txSub?.cancel();
    _detailsSub?.cancel();
    _productsSub?.cancel();
    _geminiQuestionCtrl.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool showLoading = true}) async {
    if (showLoading) setState(() => _isLoading = true);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    final results = await Future.wait([
      SupabaseService.instance.getTotalRevenue(from: todayStart),
      SupabaseService.instance.getTotalRevenue(from: weekStart),
      SupabaseService.instance.getTotalRevenue(from: monthStart),
      SupabaseService.instance.getTransactionCount(from: monthStart),
      SupabaseService.instance.getTotalUnitsSold(from: monthStart),
      SupabaseService.instance.getLowStockCount(),
      SupabaseService.instance.getDailyRevenue7Days(),
      SupabaseService.instance.getBestSellers(),
      SupabaseService.instance.getTransactionHistory(),
      SupabaseService.instance.getTransactionCount(from: todayStart),
      SupabaseService.instance.getProductPerformance(),
      SupabaseService.instance.getDailyRevenue(30),
      SupabaseService.instance.getProductDailySales(days: 14),
    ]);

    if (!mounted) return;
    setState(() {
      _revenueToday = results[0] as double;
      _revenueWeek = results[1] as double;
      _revenueMonth = results[2] as double;
      _txCountMonth = results[3] as int;
      _unitsSoldMonth = results[4] as int;
      _lowStockCount = results[5] as int;
      _dailyRevenue = results[6] as List<Map<String, dynamic>>;
      _bestSellers = results[7] as List<Map<String, dynamic>>;
      _txHistory = results[8] as List<Map<String, dynamic>>;
      _txCountToday = results[9] as int;
      _productPerf = results[10] as List<Map<String, dynamic>>;
      _revenue30 = results[11] as List<Map<String, dynamic>>;
      _productDailySales = results[12] as Map<String, List<int>>;
      _isLoading = false;
    });
  }

  // ── BUILD ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Dashboard Pemilik Toko',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
            tooltip: 'Perbarui data',
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              await SupabaseService.instance.client.auth.signOut();
            },
            tooltip: 'Keluar',
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: _kAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white,
          labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Grafik'),
            Tab(text: 'Sains Data'),
            Tab(text: 'Riwayat'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _kAccent))
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildSummaryTab(),
                _buildChartTab(),
                _buildDataScienceTab(),
                _buildHistoryTab(),
              ],
            ),
    );
  }

  // ── TAB 1: RINGKASAN ───────────────────────────────────────────────────────
  List<Map<String, dynamic>> get _restockForecasts =>
      DataScienceService.predictStockRestockLinearRegression(
        productPerf: _productPerf,
        dailySalesByProduct: _productDailySales,
      );

  ({double total, double slope}) get _revenueForecast7Days {
    final points = _revenue30
        .asMap()
        .entries
        .map((e) => SalesDataPoint(e.key, (e.value['revenue'] as num).toDouble()))
        .toList();
    if (points.length < 2) return (total: 0, slope: 0);
    final m = DataScienceService.predictFutureSales(points, 1);
    final slope = (m['slope'] as num).toDouble();
    final intercept = (m['intercept'] as num).toDouble();
    final n = points.length;
    double total = 0;
    for (int i = 1; i <= 7; i++) {
      final v = slope * (n + i) + intercept;
      total += v < 0 ? 0 : v;
    }
    return (total: total, slope: slope);
  }

  Future<void> _generateGeminiInsight() async {
    setState(() => _geminiLoading = true);
    final revForecast = _revenueForecast7Days;
    final res = await GeminiAssistantService.generateStoreInsight(
      revenueToday: _revenueToday,
      revenueWeek: _revenueWeek,
      revenueMonth: _revenueMonth,
      txToday: _txCountToday,
      txMonth: _txCountMonth,
      projectedRevenue7Days: revForecast.total,
      revenueSlope: revForecast.slope,
      bestSellers: _bestSellers,
      restockForecasts: _restockForecasts,
      customQuestion: _geminiQuestionCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _geminiResult = res;
      _geminiLoading = false;
    });
  }

  Future<void> _showGeminiApiKeyDialog() async {
    final currentKey = await GeminiAssistantService.getApiKey();
    if (!mounted) return;
    final ctrl = TextEditingController(text: currentKey);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Konfigurasi Google Gemini API',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan API Key Google Gemini untuk mengaktifkan ringkasan AI Smart Store Assistant.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini API Key',
                hintText: 'AIza...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    await GeminiAssistantService.saveApiKey(ctrl.text);
    await _checkGeminiKey();
    if (!mounted) return;
    TopNotification.show(
      context,
      ctrl.text.trim().isEmpty
          ? 'API Key Gemini dihapus (menggunakan mode lokal)'
          : 'API Key Gemini berhasil disimpan',
      TopNotificationType.success,
    );
  }

  Widget _buildSummaryTab() {
    final restockForecasts = _restockForecasts;
    return RefreshIndicator(
      onRefresh: _loadAll,
      color: _kAccent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPredictionSummaryCard(),
                const SizedBox(height: 16),
                _buildGeminiAssistantCard(),
                const SizedBox(height: 16),
                _buildRealtimeDailyCard(),
                const SizedBox(height: 20),
                _sectionTitle('Omset & Pendapatan'),
                const SizedBox(height: 10),

                // Revenue cards
                Row(
                  children: [
                    Expanded(child: _metricCard(
                      label: 'Hari Ini',
                      value: _fmt.format(_revenueToday),
                      icon: Icons.today_rounded,
                      color: const Color(0xFF1565C0),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: _metricCard(
                      label: 'Minggu Ini',
                      value: _fmt.format(_revenueWeek),
                      icon: Icons.date_range_rounded,
                      color: const Color(0xFF00838F),
                    )),
                  ],
                ),
                const SizedBox(height: 10),
                _metricCard(
                  label: 'Bulan Ini',
                  value: _fmt.format(_revenueMonth),
                  icon: Icons.calendar_month_rounded,
                  color: const Color(0xFF6A1B9A),
                  wide: true,
                ),

                const SizedBox(height: 20),
                _sectionTitle('Statistik Operasional'),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(child: _statCard(
                      label: 'Total Transaksi',
                      value: '$_txCountMonth',
                      unit: 'transaksi',
                      icon: Icons.receipt_long_rounded,
                      color: const Color(0xFF1B5E20),
                    )),
                    const SizedBox(width: 10),
                    Expanded(child: _statCard(
                      label: 'Produk Terjual',
                      value: '$_unitsSoldMonth',
                      unit: 'unit',
                      icon: Icons.sell_rounded,
                      color: const Color(0xFFBF360C),
                    )),
                  ],
                ),
                const SizedBox(height: 10),
                _statCard(
                  label: 'Stok Menipis / Perlu Restock',
                  value: '$_lowStockCount',
                  unit: 'produk',
                  icon: Icons.warning_amber_rounded,
                  color: _lowStockCount > 0 ? const Color(0xFFB71C1C) : const Color(0xFF1B5E20),
                  wide: true,
                  badge: _lowStockCount > 0 ? 'SEGERA RESTOCK' : 'AMAN',
                ),

                const SizedBox(height: 24),
                _sectionTitle('Pantauan Stok Real-Time & Estimasi Restock (Regresi Linear)'),
                const SizedBox(height: 10),
                _buildLinearRegressionStockCard(restockForecasts),

                const SizedBox(height: 24),
                _sectionTitle('5 Produk Terlaris Bulan Ini'),
                const SizedBox(height: 10),
                _buildBestSellerTable(),

                const SizedBox(height: 24),
                _sectionTitle('Preview & Ekspor / Cetak Laporan'),
                const SizedBox(height: 10),
                _buildReportPreview(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGeminiAssistantCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB3E5FC)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0277BD).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome_rounded,
                    color: _kPrimary, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Store Assistant (Google Gemini)',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: _kAccent,
                      ),
                    ),
                    Text(
                      _hasGeminiKey
                          ? 'Terhubung dengan Google Gemini API'
                          : 'Ringkasan otomatis (atur API Key untuk Gemini AI)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Atur API Key Gemini',
                onPressed: _showGeminiApiKeyDialog,
                icon: Icon(
                  Icons.key_rounded,
                  color: _hasGeminiKey ? const Color(0xFF1B5E20) : _kPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _geminiQuestionCtrl,
                  decoration: InputDecoration(
                    hintText:
                        'Tanya asisten (opsional, mis. saran stok minggu ini)...',
                    hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: _kPrimary),
                onPressed: _geminiLoading ? null : _generateGeminiInsight,
                icon: _geminiLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(
                  _geminiLoading ? 'Menganalisis...' : 'Analisis AI',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (_geminiResult != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F9FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6ECF8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _geminiResult!.fromGeminiApi
                              ? const Color(0xFF1B5E20).withValues(alpha: 0.12)
                              : const Color(0xFFE65100).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _geminiResult!.fromGeminiApi
                              ? 'Google Gemini AI'
                              : 'Ringkasan Lokal',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _geminiResult!.fromGeminiApi
                                ? const Color(0xFF1B5E20)
                                : const Color(0xFFE65100),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_geminiResult!.note != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _geminiResult!.note!,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: const Color(0xFFE65100),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SelectableText(
                    _geminiResult!.content,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      height: 1.5,
                      color: Colors.grey.shade900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLinearRegressionStockCard(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      return _emptyState('Belum ada data produk untuk analisis regresi stok.');
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status stok dihitung real-time dari stok saat ini, batas minimum manual, dan proyeksi penjualan harian 7 hari (Linear Regression).',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 12),
          ...items.take(10).map((item) {
            final status = (item['stock_status'] ?? 'Aman').toString();
            final stock = (item['stock'] as num?)?.toInt() ?? 0;
            final minStock = (item['min_stock'] as num?)?.toInt() ?? 5;
            final predicted7 =
                (item['predicted_7_days'] as num?)?.toDouble() ?? 0.0;
            final restockQty =
                (item['recommended_restock_qty'] as num?)?.toInt() ?? 0;

            final Color badgeColor;
            if (status == 'Segera Restock') {
              badgeColor = const Color(0xFFB71C1C);
            } else if (status == 'Menipis') {
              badgeColor = const Color(0xFFE65100);
            } else {
              badgeColor = const Color(0xFF1B5E20);
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FCFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: badgeColor.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? '-',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Stok: $stock unit • Min: $minStock • Prediksi 7 hari: ${predicted7.toStringAsFixed(1)} unit',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          status,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        restockQty > 0
                            ? 'Beli ulang: +$restockQty unit'
                            : 'Stok mencukupi',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: restockQty > 0
                              ? badgeColor
                              : const Color(0xFF1B5E20),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Kartu ringkasan prediksi omzet (Regresi Linear) untuk Dashboard Admin.
  Widget _buildPredictionSummaryCard() {
    final points = _revenue30
        .asMap()
        .entries
        .map((e) => SalesDataPoint(e.key, (e.value['revenue'] as num).toDouble()))
        .toList();

    double total = 0;
    double slope = 0;
    double avg = 0;
    if (points.length >= 2) {
      final m = DataScienceService.predictFutureSales(points, 1);
      slope = (m['slope'] as num).toDouble();
      final intercept = (m['intercept'] as num).toDouble();
      final n = points.length;
      for (int i = 1; i <= 7; i++) {
        final v = slope * (n + i) + intercept;
        total += v < 0 ? 0 : v;
      }
      avg = total / 7;
    }

    final trendUp = slope >= 0;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE1F5FE), Color(0xFFB3E5FC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF81D4FA), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0288D1).withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.show_chart_rounded,
                    color: Color(0xFF0277BD), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Prediksi Omzet 7 Hari (Regresi Linear)',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: const Color(0xFF01579B))),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: trendUp ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                        trendUp
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        size: 14,
                        color: trendUp
                            ? const Color(0xFF1B5E20)
                            : const Color(0xFFB71C1C)),
                    const SizedBox(width: 4),
                    Text(trendUp ? 'Naik' : 'Turun',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: trendUp
                                ? const Color(0xFF1B5E20)
                                : const Color(0xFFB71C1C))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            points.length < 2
                ? 'Data historis belum cukup untuk prediksi.'
                : _fmt.format(total),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF01579B)),
          ),
          Text('Estimasi total pendapatan 7 hari ke depan',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: const Color(0xFF01579B))),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _predictionMiniCard(
                  label: 'Rata-rata / hari',
                  value: _fmt.format(avg),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _predictionMiniCard(
                  label: 'Slope tren',
                  value: slope.toStringAsFixed(0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Dihitung dari 30 hari histori transaksi dengan rumus y = mx + b. '
            'Data diperbarui otomatis saat ada transaksi baru (Supabase Realtime).',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10, color: const Color(0xFF01579B)),
          ),
        ],
      ),
    );
  }

  Widget _predictionMiniCard({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10, color: const Color(0xFF01579B))),
          Text(value,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF01579B)),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  /// StreamBuilder langsung ke tabel `daily_reports`.
  /// Setiap transaksi baru memicu trigger DB -> baris laporan harian berubah,
  /// lalu widget ini rebuild otomatis (realtime).
  Widget _buildRealtimeDailyCard() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: SupabaseService.instance.watchDailyReports(),
      builder: (context, snapshot) {
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        Map<String, dynamic> data = {};
        for (final r in rows) {
          if (r['date']?.toString() == today) {
            data = r;
            break;
          }
        }
        final revenue = (data['total_revenue'] as num?)?.toDouble() ?? 0;
        final tx = (data['total_transactions'] as num?)?.toInt() ?? 0;
        final units = (data['total_units'] as num?)?.toInt() ?? 0;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF01579B), Color(0xFF0277BD)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFF01579B).withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text('Laporan Harian Realtime',
                      style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  const Spacer(),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _dailyMetric(
                        'Omzet', _fmt.format(revenue), Colors.white),
                  ),
                  Expanded(
                    child: _dailyMetric('Transaksi', '$tx', Colors.white),
                  ),
                  Expanded(
                    child: _dailyMetric('Unit', '$units', Colors.white),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dailyMetric(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11, color: Colors.white)),
        Text(value,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15, fontWeight: FontWeight.w800, color: color),
            overflow: TextOverflow.ellipsis),
      ],
    );
  }

  Widget _metricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    bool wide = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
                const SizedBox(height: 3),
                Text(value,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: wide ? 18 : 14,
                        fontWeight: FontWeight.w800,
                        color: color),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
    bool wide = false,
    String? badge,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11, color: Colors.grey.shade600)),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(value,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 24, fontWeight: FontWeight.w800, color: color)),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(unit,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, color: Colors.grey.shade700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(badge,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10, fontWeight: FontWeight.w700, color: color)),
            ),
        ],
      ),
    );
  }

  Widget _buildBestSellerTable() {
    if (_bestSellers.isEmpty) {
      return _emptyState('Belum ada data penjualan');
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _kPrimary.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                SizedBox(width: 28,
                    child: Text('#', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade800))),
                Expanded(child: Text('Nama Produk',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade800))),
                Text('Terjual',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade800)),
              ],
            ),
          ),
          ...List.generate(_bestSellers.length, (i) {
            final item = _bestSellers[i];
            final colors = [
              const Color(0xFFFFD700),
              const Color(0xFFC0C0C0),
              const Color(0xFFCD7F32),
              _kPrimary,
              _kPrimary,
            ];
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey.shade100)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: i < 3 ? colors[i].withValues(alpha: 0.2) : Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text('${i + 1}',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11, fontWeight: FontWeight.w800,
                                color: i < 3 ? colors[i] : Colors.grey)),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(item['product_name'] ?? '-',
                        style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _kAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('${item['total_qty']} unit',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w700, color: _kAccent)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── TAB 2: GRAFIK ──────────────────────────────────────────────────────────
  Widget _buildChartTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Tren Pendapatan 7 Hari Terakhir'),
          const SizedBox(height: 16),
          _buildRevenueChart(),
        ],
      ),
    );
  }

  Widget _buildRevenueChart() {
    if (_dailyRevenue.isEmpty) return _emptyState('Data grafik tidak tersedia');

    final maxRevenue = _dailyRevenue.fold<double>(0, (max, d) {
      final v = (d['revenue'] as double);
      return v > max ? v : max;
    });
    final yMax = maxRevenue == 0 ? 100000.0 : maxRevenue * 1.25;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: yMax,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => _kPrimary,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final day = _dailyRevenue[group.x.toInt()]['day'] as DateTime;
                      return BarTooltipItem(
                        '${_dateFmt.format(day)}\n${_fmt.format(rod.toY)}',
                        GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 11),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 52,
                      getTitlesWidget: (value, meta) {
                        if (value == 0) return const SizedBox.shrink();
                        String label;
                        if (value >= 1000000) {
                          label = '${(value / 1000000).toStringAsFixed(1)}jt';
                        } else if (value >= 1000) {
                          label = '${(value / 1000).toStringAsFixed(0)}rb';
                        } else {
                          label = value.toStringAsFixed(0);
                        }
                        return Text(label,
                            style: GoogleFonts.plusJakartaSans(fontSize: 9, color: Colors.grey.shade800));
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= _dailyRevenue.length) return const SizedBox.shrink();
                        final day = _dailyRevenue[idx]['day'] as DateTime;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('dd/M').format(day),
                            style: GoogleFonts.plusJakartaSans(fontSize: 9, color: Colors.grey.shade800),
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (v) =>
                      FlLine(color: Colors.grey.shade100, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(_dailyRevenue.length, (i) {
                  final revenue = (_dailyRevenue[i]['revenue'] as double);
                  return BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: revenue,
                      color: _kAccent,
                      width: 28,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: yMax,
                        color: Colors.grey.shade50,
                      ),
                    ),
                  ]);
                }),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Legend
          Row(
            children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: _kAccent, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 6),
              Text('Pendapatan Harian (Rp)',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
        ],
      ),
    );
  }

  // ── TAB 3: RIWAYAT TRANSAKSI ───────────────────────────────────────────────
  Widget _buildHistoryTab() {
    if (_txHistory.isEmpty) {
      return Center(child: _emptyState('Belum ada riwayat transaksi'));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      color: _kAccent,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _txHistory.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final tx = _txHistory[index];
          final items = tx['items'] as List? ?? [];
          final createdAt = DateTime.tryParse(tx['created_at'] ?? '');
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6)],
            ),
            child: ExpansionTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: CircleAvatar(
                backgroundColor: _kAccent.withValues(alpha: 0.1),
                child: const Icon(Icons.receipt_rounded, color: _kAccent, size: 20),
              ),
              title: Text(
                _fmt.format((tx['total_amount'] as num?)?.toDouble() ?? 0),
                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              subtitle: Text(
                createdAt != null ? _dtFmt.format(createdAt.toLocal()) : '-',
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: Colors.grey.shade700),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _kPrimary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tx['payment_method'] ?? 'Cash',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, fontWeight: FontWeight.w600, color: _kPrimary),
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 20),
                ],
              ),
              children: items.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('Detail tidak tersedia',
                            style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade700, fontSize: 12)),
                      )
                    ]
                  : items.map((item) {
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                        leading: const Icon(Icons.circle, size: 6, color: Colors.grey),
                        title: Text(
                          item['product_name'] ?? '-',
                          style: GoogleFonts.plusJakartaSans(fontSize: 13),
                        ),
                        trailing: Text(
                          '${item['quantity']}x  ${_fmt.format((item['subtotal'] as num?)?.toDouble() ?? 0)}',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      );
                    }).toList(),
            ),
          );
        },
      ),
    );
  }

  // ── REPORT PREVIEW / EXPORT / PRINT ────────────────────────────────────────
  Widget _buildReportPreview() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Period selector
            Text('Periode Laporan',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            Row(
              children: ['Harian', 'Bulanan'].map((p) {
                final selected = _reportPeriod == p;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _reportPeriod = p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected ? _kPrimary : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          p,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            // Ringkasan singkat
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: Colors.grey.shade700)),
                        Text(
                          _reportPeriod == 'Harian'
                              ? _fmt.format(_revenueToday)
                              : _fmt.format(_revenueMonth),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 16, fontWeight: FontWeight.w800, color: _kPrimary),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Transaksi', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: Colors.grey.shade700)),
                        Text(
                          _reportPeriod == 'Harian'
                              ? '$_txCountToday'
                              : '$_txCountMonth',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 16, fontWeight: FontWeight.w800, color: _kAccent),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Action buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _showReportPreview,
                  icon: const Icon(Icons.preview_rounded),
                  label: const Text('Preview'),
                ),
                FilledButton.icon(
                  onPressed: _exportReport,
                  icon: const Icon(Icons.file_download_rounded),
                  label: const Text('Ekspor'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _showReportPreview,
                  icon: const Icon(Icons.print_rounded),
                  label: const Text('Cetak'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _generateReportText() {
    final now = DateTime.now();
    final sb = StringBuffer();
    sb.writeln('LAPORAN PENJUALAN - ${_reportPeriod.toUpperCase()}');
    sb.writeln('Tanggal: ${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(now)}');
    sb.writeln('========================================');
    if (_reportPeriod == 'Harian') {
      sb.writeln('Omzet Hari Ini : ${_fmt.format(_revenueToday)}');
      sb.writeln('Jumlah Transaksi: $_txCountToday');
    } else {
      sb.writeln('Omzet Bulan Ini : ${_fmt.format(_revenueMonth)}');
      sb.writeln('Jumlah Transaksi: $_txCountMonth');
      sb.writeln('Produk Terjual  : $_unitsSoldMonth unit');
    }
    sb.writeln('----------------------------------------');
    sb.writeln('RIWAYAT TRANSAKSI TERBARU:');
    final list = _txHistory.take(15).toList();
    if (list.isEmpty) {
      sb.writeln('(Belum ada transaksi)');
    }
    for (final tx in list) {
      final created = DateTime.tryParse(tx['created_at'] ?? '');
      sb.writeln('');
      sb.writeln(
          '- ${created != null ? _dtFmt.format(created.toLocal()) : '-'} | ${_fmt.format((tx['total_amount'] as num?)?.toDouble() ?? 0)} | ${tx['payment_method'] ?? 'Cash'}');
      for (final item in (tx['items'] as List? ?? [])) {
        sb.writeln(
            '   * ${item['product_name']} x${item['quantity']} = ${_fmt.format((item['subtotal'] as num?)?.toDouble() ?? 0)}');
      }
    }
    sb.writeln('');
    sb.writeln('========================================');
    sb.writeln('Dicetak dari Aplikasi Kasir Retail');
    return sb.toString();
  }

  Future<void> _exportReport() async {
    final text = _generateReportText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    TopNotification.show(
      context,
      'Laporan $_reportPeriod berhasil diekspor (disalin ke clipboard).',
      TopNotificationType.success,
    );
  }

  void _showReportPreview() {
    final text = _generateReportText();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.description_rounded, color: _kPrimary),
            const SizedBox(width: 8),
            Text('Preview Laporan',
                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: GoogleFonts.robotoMono(fontSize: 11, height: 1.4),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Tutup', style: GoogleFonts.plusJakartaSans()),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!mounted) return;
              Navigator.pop(context);
              TopNotification.show(
                context,
                'Laporan disalin ke clipboard',
                TopNotificationType.success,
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text('Salin', style: GoogleFonts.plusJakartaSans()),
          ),
        ],
      ),
    );
  }

  // ── TAB: Sains Data (Supervised & Unsupervised) ──────────────────────────
  Widget _buildDataScienceTab() {
    final clusters = DataScienceService.clusterProductsKMeans(_productPerf);
    final priority = DataScienceService.priorityRestockNaiveBayes(_productPerf);
    final metrics = DataScienceService.evaluationMetrics();

    // Prediksi omzet 7 hari ke depan (Linear Regression)
    final points = _revenue30
        .asMap()
        .entries
        .map((e) => SalesDataPoint(e.key, (e.value['revenue'] as num).toDouble()))
        .toList();
    double slope = 0, intercept = 0;
    if (points.isNotEmpty) {
      final m = DataScienceService.predictFutureSales(points, 1);
      slope = (m['slope'] as num).toDouble();
      intercept = (m['intercept'] as num).toDouble();
    }
    final n = points.length;
    final projections = <double>[];
    double projectedTotal = 0;
    for (int i = 1; i <= 7; i++) {
      final v = slope * (n + i) + intercept;
      final val = v < 0 ? 0.0 : v;
      projections.add(val);
      projectedTotal += val;
    }

    // Skor kesehatan toko (PCA konseptual)
    final maxRev30 = _revenue30.fold<double>(
        0, (a, b) => math.max(a, (b['revenue'] as num).toDouble()));
    final maxTx30 = _revenue30.fold<int>(
        0, (a, b) => math.max(a, (b['txCount'] as num).toInt()));
    final health = DataScienceService.storeHealthScore(
      revenue: _revenueMonth,
      txCount: _txCountMonth,
      unitsSold: _unitsSoldMonth,
      maxRevenue: maxRev30 * 30 == 0 ? 1 : maxRev30 * 30,
      maxTx: maxTx30 * 30 == 0 ? 1 : maxTx30 * 30,
      maxUnits: _unitsSoldMonth == 0 ? 1 : _unitsSoldMonth * 2,
    );

    return RefreshIndicator(
      onRefresh: _loadAll,
      color: _kAccent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dsIntroCard(),
            const SizedBox(height: 20),

            // PCA health score
            _dsSectionHeader(
              Icons.speed_rounded,
              'Skor Kesehatan Toko',
              'PCA konseptual — 3 indikator diringkas menjadi 1 indeks 0–100.',
            ),
            const SizedBox(height: 10),
            _healthScoreCard(health),
            const SizedBox(height: 20),

            // Prediksi omzet (Supervised)
            _dsSectionHeader(
              Icons.show_chart_rounded,
              'Prediksi Omzet 7 Hari',
              'Linear Regression: y = mx + b dari histori omzet harian.',
            ),
            const SizedBox(height: 10),
            _forecastCard(projectedTotal, projections),
            const SizedBox(height: 20),

            // Klasterisasi produk (Unsupervised)
            _dsSectionHeader(
              Icons.scatter_plot_rounded,
              'Klasterisasi Produk (K-Means)',
              '3 kluster berdasarkan pola kuantitas terjual dan harga.',
            ),
            const SizedBox(height: 10),
            _clusterCard(clusters),
            const SizedBox(height: 20),

            // Prediksi stok & rekomendasi pembelian ulang (Linear Regression)
            _dsSectionHeader(
              Icons.inventory_2_rounded,
              'Status Stok & Pembelian Ulang (Linear Regression)',
              'Indikator Aman / Menipis / Segera Restock dengan estimasi jumlah pembelian ulang.',
            ),
            const SizedBox(height: 10),
            _buildLinearRegressionStockCard(_restockForecasts),
            const SizedBox(height: 20),

            // Prioritas restock (Naive Bayes)
            _dsSectionHeader(
              Icons.inventory_rounded,
              'Prioritas Restock (Naive Bayes)',
              'Posterior restock dari sinyal penjualan dan defisit stok.',
            ),
            const SizedBox(height: 10),
            _priorityRestockCard(priority.take(6).toList()),
            const SizedBox(height: 20),

            // Evaluasi model
            _dsSectionHeader(
              Icons.fact_check_rounded,
              'Evaluasi & Validasi Model',
              'Metrik klasifikasi dari confusion matrix validasi internal.',
            ),
            const SizedBox(height: 10),
            _evaluationCard(metrics),
          ],
        ),
      ),
    );
  }

  Widget _dsIntroCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFE1F5FE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFB3E5FC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _kPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.science_rounded,
                    color: _kPrimary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Laboratorium Sains Data',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _kAccent)),
                    const SizedBox(height: 2),
                    Text(
                      'Analisis supervised & unsupervised untuk mendukung keputusan stok dan omzet.',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DsBadge(label: 'Regresi Linear'),
              _DsBadge(label: 'K-Means'),
              _DsBadge(label: 'Naive Bayes'),
              _DsBadge(label: 'PCA'),
              _DsBadge(label: 'Evaluasi Model'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dsSectionHeader(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _kPrimary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _kPrimary, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _kAccent)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: Colors.grey.shade700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _healthScoreCard(double score) {
    final color = score >= 70
        ? const Color(0xFF1B5E20)
        : (score >= 40 ? const Color(0xFFBF360C) : const Color(0xFFB71C1C));
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)
        ],
      ),
      child: Row(
        children: [
          // Gauge sederhana
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 10,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                Text(
                  score.toStringAsFixed(0),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 26, fontWeight: FontWeight.w800, color: color),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Indeks Performa Toko (0–100)',
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 6),
                Text(
                  'Gabungan omzet, transaksi, dan unit terjual (reduksi dimensi konseptual PCA → 1 komponen utama).',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                Text(
                  score >= 70
                      ? 'Kondisi: Sehat'
                      : (score >= 40 ? 'Kondisi: Cukup' : 'Kondisi: Perlu Perhatian'),
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _forecastCard(double projectedTotal, List<double> projections) {
    final avg = projections.isEmpty ? 0.0 : projectedTotal / projections.length;
    final maxVal = projections.fold<double>(1.0, (a, b) => math.max(a, b));
    final yMax = maxVal <= 0 ? 1.0 : maxVal * 1.25;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Proyeksi total 7 hari ke depan',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, color: Colors.grey.shade700)),
                    const SizedBox(height: 2),
                    Text(
                      _fmt.format(projectedTotal),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _kAccent),
                    ),
                    Text(
                      'Rata-rata ${_fmt.format(avg)} / hari',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _kPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Linear Regression',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _kAccent)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (projections.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Data historis belum cukup untuk membuat proyeksi.',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, color: Colors.grey.shade700)),
              ),
            )
          else
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  maxY: yMax,
                  alignment: BarChartAlignment.spaceAround,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => _kAccent,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        return BarTooltipItem(
                          'H+${group.x + 1}\n${_fmt.format(rod.toY)}',
                          GoogleFonts.plusJakartaSans(
                              color: Colors.white, fontSize: 11),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= projections.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('H+${idx + 1}',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9, color: Colors.grey.shade700)),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (v) =>
                        FlLine(color: Colors.grey.shade100, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(projections.length, (i) {
                    return BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: projections[i],
                        color: _kPrimary,
                        width: 18,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5)),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: yMax,
                          color: const Color(0xFFF1F8FE),
                        ),
                      ),
                    ]);
                  }),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE1F0FA)),
            ),
            child: Text(
              'Metode: regresi linear sederhana y = mx + b. m = kemiringan tren, '
              'b = intercept. Proyeksi dihitung dari 30 hari histori omzet harian.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10, color: Colors.grey.shade800, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _clusterCard(Map<String, List<Map<String, dynamic>>> clusters) {
    final colors = {
      'Fast-Moving': const Color(0xFF1B5E20),
      'Moderate-Moving': const Color(0xFFBF360C),
      'Slow-Moving': const Color(0xFFB71C1C),
    };
    final total = clusters.values.fold<int>(0, (sum, items) => sum + items.length);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)
        ],
      ),
      child: Column(
        children: clusters.entries.map((e) {
          final color = colors[e.key] ?? _kPrimary;
          final count = e.value.length;
          final ratio = total == 0 ? 0.0 : count / total;
          final examples = e.value
              .take(3)
              .map((item) => item['name']?.toString() ?? '')
              .where((name) => name.isNotEmpty)
              .join(' • ');

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration:
                          BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(e.key,
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: color)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$count produk • ${(ratio * 100).toStringAsFixed(0)}%',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: color),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: color.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                if (examples.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Contoh: $examples',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10, color: Colors.grey.shade800)),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _priorityRestockCard(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return _emptyState('Data produk belum tersedia');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)
        ],
      ),
      child: Column(
        children: [
          ...items.map((item) {
            final prob =
                (item['restock_probability'] as num?)?.toDouble() ?? 0.0;
            final label = item['restock_label'] ?? '-';
            final stock = (item['stock'] as num?)?.toInt() ?? 0;
            final qty = (item['total_qty'] as num?)?.toInt() ?? 0;
            final color = prob >= 0.75
                ? const Color(0xFFB71C1C)
                : (prob >= 0.5
                    ? const Color(0xFFBF360C)
                    : const Color(0xFF1B5E20));

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item['name'] ?? '-',
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w700, fontSize: 13)),
                            const SizedBox(height: 2),
                            Text('Stok $stock • Terjual $qty unit',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    color: Colors.grey.shade700)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: color.withValues(alpha: 0.2)),
                        ),
                        child: Text(
                          '$label (${(prob * 100).toStringAsFixed(0)}%)',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: color),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: prob.clamp(0.0, 1.0).toDouble(),
                      minHeight: 7,
                      backgroundColor: color.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Text(
            'Probabilitas posterior Naive Bayes: semakin tinggi, semakin cepat '
            'produk perlu di-restock.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10, color: Colors.grey.shade700, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _evaluationCard(Map<String, double> metrics) {
    const meta = {
      'accuracy': (
        label: 'Accuracy',
        description: 'Proporsi seluruh prediksi yang benar.',
        color: Color(0xFF0D47A1),
      ),
      'precision': (
        label: 'Precision',
        description: 'Ketepatan prediksi positif restock.',
        color: Color(0xFF1B5E20),
      ),
      'recall': (
        label: 'Recall',
        description: 'Cakupan kasus restock yang terdeteksi.',
        color: Color(0xFF6A1B9A),
      ),
      'f1': (
        label: 'F1-Score',
        description: 'Keseimbangan precision dan recall.',
        color: Color(0xFFBF360C),
      ),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1F0FA)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.verified_rounded,
                    size: 18, color: _kPrimary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ringkasan Metrik Klasifikasi',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _kAccent)),
                    Text('Validasi internal • confusion matrix',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10, color: Colors.grey.shade700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: metrics.entries.map((e) {
                  final info = meta[e.key];
                  final label = info?.label ?? e.key.toUpperCase();
                  final description =
                      info?.description ?? 'Metrik evaluasi model.';
                  final color = info?.color ?? _kPrimary;
                  return SizedBox(
                    width: tileWidth,
                    child: _evaluationTile(
                      label: label,
                      value: e.value,
                      description: description,
                      color: color,
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE1F0FA)),
            ),
            child: Text(
              'Accuracy = (TP + TN) / Total  •  Precision = TP / (TP + FP)\n'
              'Recall = TP / (TP + FN)  •  F1 = 2 × (Precision × Recall) / (Precision + Recall)',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10, color: Colors.grey.shade800, height: 1.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Metrik diperoleh dari evaluasi model klasifikasi prioritas restock '
            'pada data uji internal. Nilai dapat berubah setelah model dilatih '
            'ulang dengan data terbaru.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10, color: Colors.grey.shade700, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _evaluationTile({
    required String label,
    required double value,
    required String description,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label.toUpperCase(),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: color)),
              ),
              Icon(Icons.check_circle_rounded, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text('${(value * 100).toStringAsFixed(1)}%',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10, color: Colors.grey.shade800, height: 1.3)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0).toDouble(),
              minHeight: 6,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _sectionTitle(String text) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(
            fontSize: 15, fontWeight: FontWeight.w800, color: _kAccent),
      );

  Widget _emptyState(String msg) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.bar_chart_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(msg,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(color: Colors.grey.shade700)),
          ],
        ),
      );
}

class _DsBadge extends StatelessWidget {
  final String label;
  const _DsBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB3E5FC)),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: _kAccent,
        ),
      ),
    );
  }
}