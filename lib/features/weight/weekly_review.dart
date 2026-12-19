import '../../core/gemini_json.dart';
import 'profile_insight.dart';
import 'weight_forecast.dart';

class WeekBadge {
  final String label;
  final bool earned;

  const WeekBadge(this.label, this.earned);
}

class WeeklyReview {
  final String body;
  final List<WeekBadge> badges;

  const WeeklyReview({required this.body, required this.badges});

  static Future<WeeklyReview> analyze({
    required int weekMinutes,
    required double weekActivityKcal,
    required int mealDays,
    required int mealKcal,
    required bool hasProfile,
    required bool hasGoal,
    required bool hasWeighIn,
    ProfileInsight? insight,
    WeightForecast? forecast,
  }) async {
    final json = await GeminiJson.object('''
Rédige le bilan de la semaine et décide les badges.

Contexte :
- Minutes d'activité : $weekMinutes
- Calories d'activité estimées : ${weekActivityKcal.round()}
- Jours avec au moins un repas noté : $mealDays
- Calories notées dans le journal : $mealKcal
- Profil présent : $hasProfile
- Objectif présent : $hasGoal
- Au moins une pesée : $hasWeighIn
- Profil OpenAI : ${insight?.name ?? 'aucun'}
- Lecture du profil : ${insight?.explanation ?? 'aucune'}
- Prévision : ${forecast?.headline ?? 'aucune'}
- Rythme : ${forecast?.paceLabel ?? 'inconnu'}
- Alerte de rythme : ${forecast?.rapidLoss ?? false}

Écris un bilan court en français, uniquement à partir de ce contexte.
Choisis les badges et dis s'ils sont mérités. Tu peux proposer 4 à 6 badges.
Réponds avec ce JSON :
{
  "body": "paragraphe du bilan",
  "badges": [
    {"label": "Profil", "earned": true}
  ]
}
''');
    return fromJson(json);
  }

  static WeeklyReview fromJson(Map<String, dynamic> json) {
    final body = GeminiJson.text(json['body']);
    if (body.isEmpty) throw Exception('Bilan incomplet');
    final badges = <WeekBadge>[];
    final raw = json['badges'];
    if (raw is List) {
      for (final item in raw) {
        final map = Map<String, dynamic>.from(item as Map);
        final label = GeminiJson.text(map['label']);
        if (label.isEmpty) continue;
        badges.add(WeekBadge(label, map['earned'] == true));
      }
    }
    return WeeklyReview(body: body, badges: badges);
  }
}
