import 'dart:convert';
import 'package:http/http.dart' as http;

class RouterAIService {
  static const String baseUrl = 'https://backdrop-mantra-stalling.ngrok-free.dev/v1';
  static const String apiKey = 'sk-9fdee2d2ed97c495-fsp1f2-10eec35b';

  // Mendapatkan Rangkuman Cerdas Hasil Analisis Sains Data
  static Future<String> generateSmartInsight({
    required String supervisedSummary,
    required String unsupervisedSummary,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
          'ngrok-skip-browser-warning': 'true',
        },
        body: jsonEncode({
          'model': 'gpt-4o-mini',
          'messages': [
            {
              'role': 'system',
              'content': 'Anda adalah konsultan sains data ritel toko. Berikan 3 poin saran bisnis yang singkat, praktis, dan profesional berdasarkan data analisis.',
            },
            {
              'role': 'user',
              'content': '''
Hasil analisis toko hari ini:
1. Supervised Learning (Prediksi Permintaan): $supervisedSummary
2. Unsupervised Learning (Klaster K-Means): $unsupervisedSummary

Tolong buatkan ringkasan keputusan bisnis harian untuk pemilik toko!
''',
            }
          ],
          'temperature': 0.7,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'] ?? 'Berhasil dianalisis.';
      } else {
        return 'Gagal memuat AI Insight (${response.statusCode}). Gunakan opsi manual.';
      }
    } catch (e) {
      return 'AI Insight offline / terjangkau secara lokal. Pastikan ngrok & 9Router aktif.';
    }
  }
}
