import 'dart:convert';
import 'dart:typed_data';

import 'package:main_app/core/gemini_json.dart';
import 'package:main_app/core/openai_client.dart';

import '../models/detected_food.dart';

/// Analyse un repas (photo ou texte) avec l'API OpenAI.
class MealAnalyzer {
  static const _prompt =
      '''Tu es un nutritionniste. Identifie chaque aliment du repas,
estime la quantité en grammes et les valeurs nutritionnelles (pour la quantité estimée).
Réponds UNIQUEMENT avec du JSON au format :
{"items":[{"name":"...","quantity_g":0,"calories":0,"protein":0,"carbs":0,"fat":0}]}
Noms en français. Si ce n'est pas de la nourriture, renvoie {"items":[]}.''';

  static Future<List<DetectedFood>> analyzePhoto(Uint8List jpegBytes) {
    return _call([
      {'type': 'text', 'text': _prompt},
      {
        'type': 'image_url',
        'image_url': {
          'url': 'data:image/jpeg;base64,${base64Encode(jpegBytes)}',
        },
      },
    ]);
  }

  static Future<List<DetectedFood>> analyzeText(String description) {
    return _call('$_prompt\n\nRepas : $description');
  }

  static Future<List<DetectedFood>> _call(Object content) async {
    final answer = await OpenAiClient.complete(
      json: true,
      timeout: const Duration(seconds: 25),
      messages: [
        {'role': 'user', 'content': content},
      ],
    );
    return _parse(answer);
  }

  static List<DetectedFood> _parse(String text) {
    final decoded = GeminiJson.decodeObject(text);
    final items = decoded['items'] as List<dynamic>? ?? const [];
    if (items.isEmpty) throw Exception('Aucun aliment reconnu');
    double d(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;
    return items.map((e) {
      return DetectedFood(
        name: e['name'].toString(),
        quantityG: d(e['quantity_g']),
        calories: d(e['calories']).round(),
        protein: d(e['protein']),
        carbs: d(e['carbs']),
        fat: d(e['fat']),
      );
    }).toList();
  }
}
