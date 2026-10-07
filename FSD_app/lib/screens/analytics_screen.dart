import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/supabase_service.dart';

// ─── Warna Tema Laporan ──────────────────────────────────────────────────────
const _kPrimary = Color(0xFF1A237E);
const _kAccent = Color(0xFF00BFA5);
const _kBg = Color(0xFFF5F7FA);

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
  int _unitsSoldMonth = 0;
  int _lowStockCount = 0;

  // Charts
  List<Map<String, dynamic>> _dailyRevenue = [];

  // Tables
  List<Map<String, dynamic>> _bestSellers = [];
  List<Map<String, dynamic>> _txHistory = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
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
    ]);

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
        title: Text('Laporan Toko',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
            tooltip: 'Perbarui data',
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: _kAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Grafik'),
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
                _buildHistoryTab(),
              ],
            ),
    );
  }

  // ── TAB 1: RINGKASAN ───────────────────────────────────────────────────────
  Widget _buildSummaryTab() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      color: _kAccent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                  color: const Color(0xFF2E7D32),
                )),
                const SizedBox(width: 10),
                Expanded(child: _statCard(
                  label: 'Produk Terjual',
                  value: '$_unitsSoldMonth',
                  unit: 'unit',
                  icon: Icons.sell_rounded,
                  color: const Color(0xFFE65100),
                )),
              ],
            ),
            const SizedBox(height: 10),
            _statCard(
              label: 'Stok Menipis',
              value: '$_lowStockCount',
              unit: 'produk',
              icon: Icons.warning_amber_rounded,
              color: _lowStockCount > 0 ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
              wide: true,
              badge: _lowStockCount > 0 ? 'PERLU RESTOCK' : null,
            ),

            const SizedBox(height: 24),
            _sectionTitle('5 Produk Terlaris Bulan Ini'),
            const SizedBox(height: 10),
            _buildBestSellerTable(),
          ],
        ),
      ),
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
                              fontSize: 12, color: Colors.grey.shade500)),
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
                    child: Text('#', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey))),
                Expanded(child: Text('Nama Produk',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey))),
                Text('Terjual',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey)),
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
                            style: GoogleFonts.plusJakartaSans(fontSize: 9, color: Colors.grey));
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
                            style: GoogleFonts.plusJakartaSans(fontSize: 9, color: Colors.grey),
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
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: Colors.grey),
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
                            style: GoogleFonts.plusJakartaSans(color: Colors.grey, fontSize: 12)),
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

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _sectionTitle(String text) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(
            fontSize: 15, fontWeight: FontWeight.w700, color: _kPrimary),
      );

  Widget _emptyState(String msg) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.bar_chart_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(msg,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(color: Colors.grey)),
          ],
        ),
      );
}