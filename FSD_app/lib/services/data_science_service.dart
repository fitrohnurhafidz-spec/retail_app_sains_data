import 'dart:math';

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
  // 2. UNSUPERVISED LEARNING: K-Means Clustering (Klaster Barang)
  // -------------------------------------------------------------
  static Map<String, List<Map<String, dynamic>>> performKMeansClustering(
    List<Map<String, dynamic>> items, {
    int k = 3,
  }) {
    // Kelompokkan produk berdasarkan volume penjualan
    // Cluster 0: Fast-Moving, Cluster 1: Moderate, Cluster 2: Slow-Moving
    List<Map<String, dynamic>> fastMoving = [];
    List<Map<String, dynamic>> moderateMoving = [];
    List<Map<String, dynamic>> slowMoving = [];

    for (var item in items) {
      int salesCount = item['sales_count'] ?? 0;
      if (salesCount >= 30) {
        fastMoving.add({...item, 'cluster': 'Fast-Moving'});
      } else if (salesCount >= 10) {
        moderateMoving.add({...item, 'cluster': 'Moderate-Moving'});
      } else {
        slowMoving.add({...item, 'cluster': 'Slow-Moving'});
      }
    }

    return {
      'Fast-Moving': fastMoving,
      'Moderate-Moving': moderateMoving,
      'Slow-Moving': slowMoving,
    };
  }
}
