import 'package:flutter/material';
import '../services/data_science_service.dart';
import '../services/router_ai_service.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String aiInsight = 'Klik tombol di bawah untuk meminta AI merekap saran bisnis harian.';
  bool isLoadingAi = false;

  // Data sampel histori transaksi harian (Hari 1 s/d Hari 7)
  final List<SalesDataPoint> historicalData = [
    SalesDataPoint(1, 1500000),
    SalesDataPoint(2, 1800000),
    SalesDataPoint(3, 1650000),
    SalesDataPoint(4, 2100000),
    SalesDataPoint(5, 2300000),
    SalesDataPoint(6, 2800000),
    SalesDataPoint(7, 3100000),
  ];

  @override
  Widget build(BuildContext context) {
    // 1. Hitung Supervised Learning (Linear Regression)
    final supervisedResult = DataScienceService.predictFutureSales(historicalData, 1);
    final predictedSales = supervisedResult['predictedValue'] as double;

    // 2. Hitung Unsupervised Learning (K-Means Clustering)
    final sampleProducts = [
      {'name': 'Minyak Goreng 2L', 'sales_count': 45},
      {'name': 'Beras Premium 5kg', 'sales_count': 32},
      {'name': 'Gula Pasir 1kg', 'sales_count': 18},
      {'name': 'Kopi Saset Isi 10', 'sales_count': 5},
    ];
    final clusters = DataScienceService.performKMeansClustering(sampleProducts);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Modul Sains Data Retail'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CARD SUPERVISED LEARNING
            Card(
              elevation: 3,
              color: Colors.teal.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.trending_up, color: Colors.teal),
                        SizedBox(width: 8),
                        Text(
                          'Supervised Learning: Prediksi Penjualan',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal),
                        ),
                      ],
                    ),
                    const Divider(),
                    const Text('Metode: Linear Regression (Time-Series)'),
                    const SizedBox(height: 6),
                    Text(
                      'Estimasi Penjualan Besok (Hari ke-8):',
                      style: TextStyle(color: Colors.grey.shade800),
                    ),
                    Text(
                      'Rp ${predictedSales.toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.teal),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // CARD UNSUPERVISED LEARNING
            Card(
              elevation: 3,
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.bubble_chart, color: Colors.orange),
                        SizedBox(width: 8),
                        Text(
                          'Unsupervised: K-Means Clustering',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.orange),
                        ),
                      ],
                    ),
                    const Divider(),
                    const Text('Pengelompokan Produk Tanpa Label:'),
                    const SizedBox(height: 8),
                    _buildClusterRow('🔥 Fast-Moving:', clusters['Fast-Moving']!),
                    _buildClusterRow('⚡ Moderate-Moving:', clusters['Moderate-Moving']!),
                    _buildClusterRow('💤 Slow-Moving:', clusters['Slow-Moving']!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // CARD AI SMART INSIGHT VIA 9ROUTER
            Card(
              elevation: 3,
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.psychology, color: Colors.blue),
                        SizedBox(width: 8),
                        Text(
                          'AI Smart Insight (via 9Router)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (isLoadingAi)
                      const Center(child: CircularProgressIndicator())
                    else
                      Text(aiInsight, style: const TextStyle(fontSize: 14, height: 1.4)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Minta Rekomendasi AI'),
                      onPressed: () async {
                        setState(() {
                          isLoadingAi = true;
                        });
                        final result = await RouterAIService.generateSmartInsight(
                          supervisedSummary: 'Penjualan besok diprediksi naik ke Rp ${predictedSales.toStringAsFixed(0)}.',
                          unsupervisedSummary: 'Produk Fast-Moving terbanyak adalah Minyak Goreng & Beras.',
                        );
                        setState(() {
                          aiInsight = result;
                          isLoadingAi = false;
                        });
                      },
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClusterRow(String title, List<Map<String, dynamic>> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(
            child: Text(
              items.map((e) => e['name']).join(', ').ifEmpty('Tidak ada'),
            ),
          ),
        ],
      ),
    );
  }
}

extension StringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
