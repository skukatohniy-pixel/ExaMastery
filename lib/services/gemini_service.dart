import 'dart:convert';
import 'package:http/http.dart' as http;

class GeminiService {
  static const List<String> preferredModels = [
    'gemini-3.8-flash',
    'gemini-3.8-flash-lite',
    'gemini-2.5-flash',
  ];

  static Future<String> ask({
    required String apiKey,
    required String prompt,
    String? systemContext,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      return 'Укажите ваш Gemini API Key в Профиле (раздел «Настройки ИИ»), чтобы пользоваться ИИ-репетитором.';
    }

    final modelsToTry = List<String>.from(preferredModels);

    for (final model in modelsToTry) {
      final res = await _callModel(
        apiKey: key,
        model: model,
        prompt: prompt,
        systemContext: systemContext,
      );
      if (res != null) return res;
    }

    // Fallback: ListModels
    try {
      final listUri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models?key=$key',
      );
      final listResp =
          await http.get(listUri).timeout(const Duration(seconds: 10));
      if (listResp.statusCode == 200) {
        final data = jsonDecode(listResp.body) as Map<String, dynamic>;
        final models = (data['models'] as List? ?? [])
            .where((m) {
              final methods = (m['supportedGenerationMethods'] as List? ?? []);
              return methods.contains('generateContent');
            })
            .map((m) => m['name'].toString().replaceFirst('models/', ''))
            .toList();
        for (final m in models.take(3)) {
          final res = await _callModel(
            apiKey: key,
            model: m,
            prompt: prompt,
            systemContext: systemContext,
          );
          if (res != null) return res;
        }
      }
    } catch (_) {}

    return 'Не удалось получить ответ от Gemini. Проверьте интернет-соединение и корректность API-ключа в Профиле.';
  }

  static Future<String?> _callModel({
    required String apiKey,
    required String model,
    required String prompt,
    String? systemContext,
  }) async {
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );
      final fullPrompt = systemContext != null && systemContext.isNotEmpty
          ? '$systemContext\n\nВопрос ученика: $prompt'
          : prompt;
      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': fullPrompt}
            ]
          }
        ],
      });
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final cands = decoded['candidates'] as List?;
        if (cands != null && cands.isNotEmpty) {
          final parts = cands[0]['content']?['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            return parts[0]['text']?.toString() ?? '';
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
