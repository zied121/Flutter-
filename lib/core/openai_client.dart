import 'dart:convert';

import 'package:http/http.dart' as http;

import 'app_config.dart';

/// Shared OpenAI chat caller. Tries the configured model, then a lighter fallback.
class OpenAiClient {
  static Future<String> complete({
    required List<Map<String, dynamic>> messages,
    double temperature = 0.3,
    double? topP,
    int? maxTokens,
    bool json = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final apiKey = AppConfig.openaiApiKey.trim();
    if (apiKey.isEmpty) {
      throw Exception('Clé OpenAI manquante.');
    }

    final models = <String>[];
    for (final candidate in [
      AppConfig.openaiModel,
      'gpt-4.1-mini',
      'gpt-4o-mini',
    ]) {
      if (candidate.isNotEmpty && !models.contains(candidate)) {
        models.add(candidate);
      }
    }

    var lastError = 'Erreur inconnue';
    for (var index = 0; index < models.length; index++) {
      final model = models[index];
      final attempts = index == 0 ? 2 : 1;
      for (var attempt = 0; attempt < attempts; attempt++) {
        if (attempt > 0) {
          await Future.delayed(Duration(milliseconds: 700 * attempt));
        }
        try {
          final body = <String, dynamic>{
            'model': model,
            'temperature': temperature,
            'messages': messages,
          };
          if (topP != null) body['top_p'] = topP;
          if (maxTokens != null) body['max_tokens'] = maxTokens;
          if (json) body['response_format'] = {'type': 'json_object'};

          final resp = await http
              .post(
                Uri.parse('https://api.openai.com/v1/chat/completions'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $apiKey',
                },
                body: jsonEncode(body),
              )
              .timeout(timeout);
          final text = utf8.decode(resp.bodyBytes);
          if (resp.statusCode >= 200 && resp.statusCode <= 299) {
            final decoded = jsonDecode(text) as Map<String, dynamic>;
            final choices = decoded['choices'] as List<dynamic>?;
            if (choices == null || choices.isEmpty) {
              throw Exception('Réponse OpenAI vide');
            }
            final message = (choices.first as Map)['message'] as Map?;
            final content = message?['content']?.toString().trim() ?? '';
            if (content.isEmpty) throw Exception('Réponse OpenAI vide');
            return content;
          }
          lastError = 'Erreur API ${resp.statusCode}';
          final temporary = [429, 500, 502, 503, 504].contains(resp.statusCode);
          if (resp.statusCode == 404 || !temporary) break;
        } catch (e) {
          lastError = e is Exception
              ? e.toString().replaceAll('Exception: ', '')
              : '$e';
        }
      }
    }
    throw Exception(lastError);
  }
}
