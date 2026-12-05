import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GeminiInsightResult {
  final String content;
  final bool fromGeminiApi;
  final String? note;

  const GeminiInsightResult({
    required this.content,
    required this.fromGeminiApi,
    this.note,
  });
}

class GeminiAssistantService {
  static const String _compileTimeApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const String _prefKey = 'gemini_api_key';
  static const String _model = 'gemini-2.5-flash';

  static Future<String> getApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey)?.trim() ?? '';
      if (saved.isNotEmpty) return saved;
    } catch (_) {
      // Abaikan jika SharedPreferences belum tersedia (mis. saat test)
    }
    return _compileTimeApiKey.trim();
  }

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = key.trim();
    if (cleaned.isEmpty) {
      await prefs.remove(_prefKey);
    } else {
      await prefs.setString(_prefKey, cleaned);
    }
  }

  static Future<bool> hasApiKey() async {
    final key = await getApiKey();
    return key.isNotEmpty;
  }

  static Future<GeminiInsightResult> generateStoreInsight({
    required double revenueToday,
    required double revenueWeek,
    required double revenueMonth,
    required int txToday,
    required int txMonth,
    required double projectedRevenue7Days,
    required double revenueSlope,
    required List<Map<String, dynamic>> bestSellers,
    required List<Map<String, dynamic>> restockForecasts,
    String? customQuestion,
  }) async {
    final apiKey = await getApiKey();
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    final urgentItems = restockForecasts
        .where((e) => e['stock_status'] != 'Aman')
        .take(6)
        .toList();

    if (apiKey.isEmpty) {
      return GeminiInsightResult(
        content: _buildLocalFallbackInsight(
          fmt: fmt,
          revenueToday: revenueToday,
          revenueWeek: revenueWeek,
          revenueMonth: revenueMonth,
          txToday: txToday,
          projectedRevenue7Days: projectedRevenue7Days,
          revenueSlope: revenueSlope,
          bestSellers: bestSellers,
          urgentItems: urgentItems,
        ),
        fromGeminiApi: false,
        note:
            'API Key Google Gemini belum diatur. Menampilkan ringkasan analitik lokal — atur API Key Gemini untuk insight AI interaktif.',
      );
    }

    final bestSellerText = bestSellers.isEmpty
        ? '- Belum ada data penjualan produk.'
        : bestSellers
            .take(5)
            .map((e) => '- ${e['product_name']}: ${e['total_qty']} unit terjual')
            .join('\n');

    final stockText = urgentItems.isEmpty
        ? '- Seluruh stok produk saat ini berstatus Aman.'
        : urgentItems
            .map((e) =>
                '- ${e['name']} | Status: ${e['stock_status']} | Stok: ${e['stock']} (Min: ${e['min_stock']}) | Prediksi 7 hari: ${(e['predicted_7_days'] as num).toStringAsFixed(1)} unit | Saran beli ulang: +${e['recommended_restock_qty']} unit')
            .join('\n');

    final questionBlock = (customQuestion != null && customQuestion.trim().isNotEmpty)
        ? '\nPertanyaan tambahan pemilik toko: ${customQuestion.trim()}\n'
        : '';

    final prompt = '''
Kamu adalah Smart Store Assistant untuk aplikasi Kasir Retail Cerdas (Smart Retail POS).
Berikan analisis singkat, terstruktur, dan praktis dalam Bahasa Indonesia berdasarkan data real-time toko berikut:

Ringkasan Omzet:
- Omzet Hari Ini: ${fmt.format(revenueToday)} ($txToday transaksi)
- Omzet Minggu Ini: ${fmt.format(revenueWeek)}
- Omzet Bulan Ini: ${fmt.format(revenueMonth)} ($txMonth transaksi)
- Prediksi Omzet 7 Hari ke Depan (Linear Regression): ${fmt.format(projectedRevenue7Days)} (tren harian/slope: ${revenueSlope >= 0 ? 'naik' : 'turun'} ${fmt.format(revenueSlope.abs())}/hari)

Produk Terlaris:
$bestSellerText

Hasil Analisis Stok & Regresi Penjualan Harian:
$stockText
$questionBlock
Format jawaban yang diinginkan (maksimal ~220 kata, gunakan bullet points yang jelas):
1. Ringkasan Insight Penjualan
2. Saran Prioritas Restock & Estimasi Pembelian Ulang
3. Rekomendasi Aksi Cepat Pemilik Toko
''';

    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$apiKey',
      );
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ],
                }
              ],
              'generationConfig': {
                'temperature': 0.5,
                'maxOutputTokens': 600,
              },
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = json['candidates'] as List?;
        final parts = candidates != null && candidates.isNotEmpty
            ? (candidates[0]['content']?['parts'] as List?)
            : null;
        final text = parts != null && parts.isNotEmpty
            ? (parts[0]['text']?.toString().trim() ?? '')
            : '';

        if (text.isNotEmpty) {
          return GeminiInsightResult(
            content: text,
            fromGeminiApi: true,
          );
        }
      }

      return GeminiInsightResult(
        content: _buildLocalFallbackInsight(
          fmt: fmt,
          revenueToday: revenueToday,
          revenueWeek: revenueWeek,
          revenueMonth: revenueMonth,
          txToday: txToday,
          projectedRevenue7Days: projectedRevenue7Days,
          revenueSlope: revenueSlope,
          bestSellers: bestSellers,
          urgentItems: urgentItems,
        ),
        fromGeminiApi: false,
        note:
            'Google Gemini API mengembalikan status ${response.statusCode}. Menampilkan ringkasan analitik lokal.',
      );
    } catch (_) {
      return GeminiInsightResult(
        content: _buildLocalFallbackInsight(
          fmt: fmt,
          revenueToday: revenueToday,
          revenueWeek: revenueWeek,
          revenueMonth: revenueMonth,
          txToday: txToday,
          projectedRevenue7Days: projectedRevenue7Days,
          revenueSlope: revenueSlope,
          bestSellers: bestSellers,
          urgentItems: urgentItems,
        ),
        fromGeminiApi: false,
        note:
            'Tidak dapat menjangkau Google Gemini API. Menampilkan ringkasan analitik lokal.',
      );
    }
  }

  static String _buildLocalFallbackInsight({
    required NumberFormat fmt,
    required double revenueToday,
    required double revenueWeek,
    required double revenueMonth,
    required int txToday,
    required double projectedRevenue7Days,
    required double revenueSlope,
    required List<Map<String, dynamic>> bestSellers,
    required List<Map<String, dynamic>> urgentItems,
  }) {
    final sb = StringBuffer();
    sb.writeln('1. Ringkasan Insight Penjualan');
    sb.writeln(
      '• Omzet hari ini tercatat ${fmt.format(revenueToday)} dari $txToday transaksi '
      '(minggu ini ${fmt.format(revenueWeek)}, bulan ini ${fmt.format(revenueMonth)}).',
    );
    sb.writeln(
      '• Model Regresi Linear memproyeksikan omzet 7 hari ke depan sekitar ${fmt.format(projectedRevenue7Days)} '
      'dengan tren ${revenueSlope >= 0 ? 'meningkat' : 'menurun'}.',
    );
    if (bestSellers.isNotEmpty) {
      final top = bestSellers.first;
      sb.writeln(
        '• Produk paling diminati saat ini: ${top['product_name']} (${top['total_qty']} unit terjual).',
      );
    }

    sb.writeln('');
    sb.writeln('2. Saran Prioritas Restock & Pembelian Ulang');
    if (urgentItems.isEmpty) {
      sb.writeln('• Semua produk berada pada status stok Aman. Belum ada kebutuhan restock mendesak.');
    } else {
      for (final item in urgentItems.take(4)) {
        sb.writeln(
          '• ${item['name']} (${item['stock_status']}): stok tersisa ${item['stock']} unit '
          '(min ${item['min_stock']}). Disarankan beli ulang +${item['recommended_restock_qty']} unit.',
        );
      }
    }

    sb.writeln('');
    sb.writeln('3. Rekomendasi Aksi Cepat');
    if (urgentItems.isNotEmpty) {
      sb.writeln(
        '• Prioritaskan pemesanan ulang untuk ${urgentItems.length} produk berstatus Menipis/Segera Restock agar terhindar dari stockout.',
      );
    } else {
      sb.writeln('• Pertahankan ketersediaan produk terlaris dan pantau tren penjualan harian secara berkala.');
    }
    return sb.toString().trim();
  }
}
