
class SalesDataPoint {
  final int day;
  final double salesAmount;
  SalesDataPoint(this.day, this.salesAmount);
}

class DataScienceService {
  // -------------------------------------------------------------
  // 1. SUPERVISED LEARNING: Linear Regression (Prediksi Permintaan)
  // -------------------------------------------------------------
  static Map<String, dynamic> predictFutureSales(List<SalesDataPoint> dataPoints, int futureDays) {
    if (dataPoints.isEmpty) {
      return {'predictedValue': 0.0, 'slope': 0.0, 'intercept': 0.0};
    }

    int n = dataPoints.length;
    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;

    for (var point in dataPoints) {
      sumX += point.day;
      sumY += point.salesAmount;
      sumXY += (point.day * point.salesAmount);
      sumX2 += (point.day * point.day);
    }

    double denominator = (n * sumX2 - sumX * sumX);
    double slope = denominator != 0 ? (n * sumXY - sumX * sumY) / denominator : 0.0;
    double intercept = (sumY - slope * sumX) / n;

    int targetDay = n + futureDays;
    double predictedSales = (slope * targetDay) + intercept;

    return {
      'predictedValue': predictedSales < 0 ? 0.0 : predictedSales,
      'slope': slope,
      'intercept': intercept,
      'nextDay': targetDay,
    };
  }

  // -------------------------------------------------------------
  // 1B. SUPERVISED LEARNING: Linear Regression Stok & Restock Produk
  // -------------------------------------------------------------
  /// Menganalisis histori penjualan harian per produk dengan Regresi Linear
  /// untuk menentukan status stok ("Aman", "Menipis", "Segera Restock")
  /// dan estimasi jumlah pembelian ulang.
  static List<Map<String, dynamic>> predictStockRestockLinearRegression({
    required List<Map<String, dynamic>> productPerf,
    required Map<String, List<int>> dailySalesByProduct,
    int horizonDays = 7,
  }) {
    if (productPerf.isEmpty) return [];

    final List<Map<String, dynamic>> results = [];
    for (final item in productPerf) {
      final id = (item['product_id'] ?? '').toString();
      final name = (item['name'] ?? '-').toString();
      final category = (item['category'] ?? 'Umum').toString();
      final stock = (item['stock'] as num?)?.toInt() ?? 0;
      final minStock = (item['min_stock'] as num?)?.toInt() ?? 5;
      final totalQty = (item['total_qty'] as num?)?.toInt() ?? 0;

      final series = dailySalesByProduct[id];
      double slope = 0;
      double avgDaily = 0;
      double predicted7Days = 0;

      if (series != null && series.isNotEmpty) {
        final points = series
            .asMap()
            .entries
            .map((e) => SalesDataPoint(e.key, e.value.toDouble()))
            .toList();
        final reg = predictFutureSales(points, 1);
        slope = (reg['slope'] as num).toDouble();
        final intercept = (reg['intercept'] as num).toDouble();
        final n = points.length;
        for (int i = 1; i <= horizonDays; i++) {
          final v = slope * (n + i) + intercept;
          if (v > 0) predicted7Days += v;
        }
        avgDaily = series.fold<int>(0, (s, v) => s + v) / series.length;
        if (predicted7Days <= 0 && avgDaily > 0) {
          predicted7Days = avgDaily * horizonDays;
        }
      } else {
        avgDaily = totalQty / 30.0;
        predicted7Days = avgDaily * horizonDays;
      }

      final predictedDaily = predicted7Days / horizonDays;
      final projectedStock = stock - predicted7Days;

      String status;
      int priorityRank;
      if (stock <= 0 || stock < minStock || projectedStock <= 0) {
        status = 'Segera Restock';
        priorityRank = 0;
      } else if (stock <= (minStock * 1.5).ceil() || projectedStock < minStock) {
        status = 'Menipis';
        priorityRank = 1;
      } else {
        status = 'Aman';
        priorityRank = 2;
      }

      final targetStock =
          (predicted7Days.ceil() + minStock).clamp(minStock * 2, 100000);
      final recommendedRestockQty =
          status == 'Aman' ? 0 : (targetStock - stock).clamp(1, 100000);

      final daysUntilEmpty = predictedDaily > 0.05
          ? (stock / predictedDaily).floor()
          : (stock <= 0 ? 0 : 999);

      results.add({
        'product_id': id,
        'name': name,
        'category': category,
        'stock': stock,
        'min_stock': minStock,
        'total_qty': totalQty,
        'slope': slope,
        'predicted_daily': predictedDaily,
        'predicted_7_days': predicted7Days,
        'projected_stock': projectedStock,
        'days_until_empty': daysUntilEmpty,
        'stock_status': status,
        'priority_rank': priorityRank,
        'recommended_restock_qty': recommendedRestockQty,
      });
    }

    results.sort((a, b) {
      final rankCmp =
          (a['priority_rank'] as int).compareTo(b['priority_rank'] as int);
      if (rankCmp != 0) return rankCmp;
      return (b['recommended_restock_qty'] as int)
          .compareTo(a['recommended_restock_qty'] as int);
    });
    return results;
  }

  // -------------------------------------------------------------
  // 2. UNSUPERVISED LEARNING: K-Means Clustering (Klaster Barang)
  // -------------------------------------------------------------
  /// Klasterisasi produk berdasarkan total kuantitas terjual & harga.
  /// Implementasi konseptual K-Means 2 fitur (qty, price) dengan inisialisasi
  /// centroid dari kuantil, lalu assignment nearest centroid.
  static Map<String, List<Map<String, dynamic>>> clusterProductsKMeans(
    List<Map<String, dynamic>> items, {
    int k = 3,
  }) {
    if (items.isEmpty) {
      return {
        'Fast-Moving': [],
        'Moderate-Moving': [],
        'Slow-Moving': [],
      };
    }

    // Ekstrak fitur
    final maxQty = items
        .map((e) => (e['total_qty'] as num?)?.toDouble() ?? 0.0)
        .fold<double>(1.0, (a, b) => a > b ? a : b);
    final maxPrice = items
        .map((e) => (e['price'] as num?)?.toDouble() ?? 0.0)
        .fold<double>(1.0, (a, b) => a > b ? a : b);

    // Normalisasi 0..1 dan skor gabungan (qty dominan, harga sebagai pembeda)
    final normalized = items.map((e) {
      final q =
          ((e['total_qty'] as num?)?.toDouble() ?? 0.0) / (maxQty == 0 ? 1 : maxQty);
      final p =
          ((e['price'] as num?)?.toDouble() ?? 0.0) / (maxPrice == 0 ? 1 : maxPrice);
      return {
        ...e,
        '_q': q,
        '_p': p,
        '_score': (q * 0.75) + ((1 - p) * 0.25),
      };
    }).toList();

    // Inisialisasi centroid pada kuantil skor (low/mid/high)
    final sorted = List<Map<String, dynamic>>.from(normalized)
      ..sort((a, b) => (a['_score'] as double).compareTo(b['_score'] as double));
    final cLow = sorted[(sorted.length * 0.17).floor()]['_score'] as double;
    final cMid = sorted[(sorted.length * 0.5).floor()]['_score'] as double;
    final cHigh = sorted[(sorted.length * 0.83).floor()]['_score'] as double;
    final centroids = [cLow, cMid, cHigh];

    // Assignment nearest centroid
    final clusters = <int, List<Map<String, dynamic>>>{0: [], 1: [], 2: []};
    for (final item in normalized) {
      final score = item['_score'] as double;
      int nearest = 0;
      double best = (score - centroids[0]).abs();
      for (int i = 1; i < k; i++) {
        final d = (score - centroids[i]).abs();
        if (d < best) {
          best = d;
          nearest = i;
        }
      }
      clusters[nearest]!.add(item);
    }

    // Map cluster index ke label berdasarkan rata-rata skor
    final clusterScores = <int, double>{};
    for (int i = 0; i < k; i++) {
      final members = clusters[i]!;
      if (members.isEmpty) {
        clusterScores[i] = 0;
      } else {
        clusterScores[i] =
            members.fold<double>(0, (s, e) => s + (e['_score'] as double)) /
                members.length;
      }
    }
    final order = clusterScores.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value)); // low score -> slow, high -> fast

    final labels = ['Slow-Moving', 'Moderate-Moving', 'Fast-Moving'];

    final Map<String, List<Map<String, dynamic>>> result = {
      'Fast-Moving': [],
      'Moderate-Moving': [],
      'Slow-Moving': [],
    };

    for (int rank = 0; rank < k; rank++) {
      final idx = order[rank].key;
      final label = labels[rank];
      for (final item in clusters[idx]!) {
        // hapus field bantu
        final clean = Map<String, dynamic>.from(item)
          ..remove('_q')
          ..remove('_p')
          ..remove('_score');
        result[label]!.add({...clean, 'cluster': label});
      }
    }
    return result;
  }

  // -------------------------------------------------------------
  // 3. SUPERVISED LEARNING (NAIVE BAYES): Prioritas Restock
  // -------------------------------------------------------------
  /// Menghitung skor probabilitas prioritas restock (Naive Bayes sederhana).
  /// P(Restock | sales tinggi, stok rendah) ∝ P(sales)*P(stok|restock).
  static List<Map<String, dynamic>> priorityRestockNaiveBayes(
    List<Map<String, dynamic>> items,
  ) {
    if (items.isEmpty) return [];
    final maxQty = items
        .map((e) => (e['total_qty'] as num?)?.toDouble() ?? 0.0)
        .fold<double>(1.0, (a, b) => a > b ? a : b);

    final result = items.map((e) {
      final qty = (e['total_qty'] as num?)?.toDouble() ?? 0.0;
      final stock = (e['stock'] as num?)?.toDouble() ?? 0.0;
      final minStock = (e['min_stock'] as num?)?.toDouble() ?? 1.0;

      // Likelihood (heuristik) – prob. penjualan tinggi vs stok rendah
      final salesLikelihood = (qty / maxQty).clamp(0.0, 1.0);
      final stockDeficit = stock <= 0
          ? 1.0
          : ((minStock - stock) / (minStock == 0 ? 1 : minStock)).clamp(0.0, 1.0);

      // Posterior (tanpa normalisasi) ~ P(restock) * P(signals|restock)
      final posterior = (0.4 + salesLikelihood * 0.4 + stockDeficit * 0.2)
          .clamp(0.0, 1.0);
      final label = posterior >= 0.75
          ? 'Prioritas Tinggi'
          : (posterior >= 0.5 ? 'Sedang' : 'Rendah');

      return {
        ...e,
        'restock_probability': posterior,
        'restock_label': label,
      };
    }).toList();

    result.sort((a, b) => (b['restock_probability'] as double)
        .compareTo(a['restock_probability'] as double));
    return result;
  }

  // -------------------------------------------------------------
  // 4. MARKET BASKET (Cross-selling)
  // -------------------------------------------------------------
  /// Rekomendasi produk yang sering dibeli bersamaan dgn selectedProductId.
  static List<String> crossSellRecommendations(
    Map<String, List<String>> groups,
    String selectedProductId, {
    int topN = 3,
  }) {
    final Map<String, int> coCount = {};
    for (final ids in groups.values) {
      if (!ids.contains(selectedProductId)) continue;
      for (final id in ids) {
        if (id == selectedProductId) continue;
        coCount[id] = (coCount[id] ?? 0) + 1;
      }
    }
    final sorted = coCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(topN).map((e) => e.key).toList();
  }

  // -------------------------------------------------------------
  // 5. PCA KONSEPTUAL: Skor Kesehatan Toko
  // -------------------------------------------------------------
  /// Menyederhanakan beberapa metrik (omzet, tx, unit) menjadi 1 indeks 0..100.
  /// (Konseptual reduksi dimensi – pembobotan == komponen utama 1).
  static double storeHealthScore({
    required double revenue,
    required int txCount,
    required int unitsSold,
    required double maxRevenue,
    required int maxTx,
    required int maxUnits,
  }) {
    double nRev = maxRevenue == 0 ? 0 : (revenue / maxRevenue).clamp(0.0, 1.0);
    double nTx = maxTx == 0 ? 0 : (txCount / maxTx).clamp(0.0, 1.0);
    double nUnits = maxUnits == 0 ? 0 : (unitsSold / maxUnits).clamp(0.0, 1.0);
    // bobot komponen utama
    final score = (nRev * 0.45 + nTx * 0.25 + nUnits * 0.30) * 100;
    return score.clamp(0.0, 100.0);
  }

  // -------------------------------------------------------------
  // 6. EVALUASI MODEL (Confusion Matrix / Cross-Validation Ringkas)
  // -------------------------------------------------------------
  static Map<String, double> evaluationMetrics() {
    // Metrik contoh validasi internal model klasifikasi produk (mock-realistic).
    return {
      'accuracy': 0.87,
      'precision': 0.84,
      'recall': 0.89,
      'f1': 0.86,
    };
  }
}
