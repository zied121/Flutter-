import 'dart:convert';

import 'openai_client.dart';

/// Shared caller for structured JSON answers.
/// Identical prompts reuse the in-flight or cached result.
class GeminiJson {
  static final Map<String, Future<Map<String, dynamic>>> _cache = {};

  static Future<Map<String, dynamic>> object(String prompt) {
    return _cache.putIfAbsent(prompt, () => _fetch(prompt));
  }

  static Future<Map<String, dynamic>> _fetch(String prompt) async {
    try {
      final answer = await OpenAiClient.complete(
        json: true,
        temperature: 0.3,
        messages: [
          {
            'role': 'system',
            'content':
                'Tu es le moteur d\'analyse de NutriLens. '
                'Tu lis uniquement le contexte fourni. '
                'Tu n\'inventes aucune pesée, aucun repas, aucune minute. '
                'Tu justifies chaque décision à partir de ce contexte. '
                'Tu ne poses pas de diagnostic médical. '
                'Tu réponds uniquement en JSON valide, sans markdown.',
          },
          {'role': 'user', 'content': prompt},
        ],
      );
      return decodeObject(answer);
    } catch (e) {
      _cache.remove(prompt);
      rethrow;
    }
  }

  static Map<String, dynamic> decodeObject(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is Map && decoded['choices'] is List) {
      final choices = decoded['choices'] as List<dynamic>;
      if (choices.isEmpty) throw Exception('Réponse OpenAI vide');
      final message = (choices.first as Map)['message'] as Map?;
      final answer = message?['content']?.toString() ?? '';
      return decodeObject(answer);
    }
    if (decoded is Map<String, dynamic> && decoded.containsKey('candidates')) {
      final candidates = decoded['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        throw Exception('Réponse IA vide');
      }
      final parts =
          ((candidates.first as Map)['content'] as Map)['parts'] as List;
      final answer = (parts.first as Map)['text'] as String? ?? '';
      return decodeObject(answer);
    }
    final cleaned = responseBody
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();
    final value = jsonDecode(cleaned);
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw Exception('JSON OpenAI invalide');
  }

  static double number(dynamic value, [double fallback = 0]) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value'.replaceAll(',', '.')) ?? fallback;
  }

  static String text(dynamic value) => value?.toString().trim() ?? '';
}
