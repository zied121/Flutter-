import '../../core/gemini_json.dart';
import 'goal.dart';
import 'user_profile.dart';

/// Profile, pace, and goal proposed by OpenAI from the user's context.
class ProfileInsight {
  final String name;
  final String explanation;
  final GoalType suggestedType;
  final double weeklyKg;
  final double kcal;
  final Goal goal;

  const ProfileInsight({
    required this.name,
    required this.explanation,
    required this.suggestedType,
    required this.weeklyKg,
    required this.kcal,
    required this.goal,
  });

  String get paceLabel {
    if (weeklyKg.abs() < 0.05) return 'Maintien du poids';
    final amount = weeklyKg.abs().toStringAsFixed(1).replaceAll('.', ',');
    final sign = weeklyKg < 0 ? '−' : '+';
    return '$sign $amount kg / semaine';
  }

  static Future<ProfileInsight?> analyze({
    required UserProfile profile,
    required double? weightKg,
    int? loggedMinutes,
    DateTime? now,
  }) async {
    final weight = weightKg;
    if (weight == null) return null;
    final today = now ?? DateTime.now();
    final prefs = profile.preferences.map((p) => p.label).join(', ');
    final json = await GeminiJson.object('''
Analyse ce profil NutriLens et propose un objectif réaliste.

Contexte :
- Date : ${today.toIso8601String().substring(0, 10)}
- Sexe : ${profile.sex.label}
- Âge : ${profile.age} ans
- Taille : ${profile.heightCm} cm
- Poids actuel : $weight kg
- Activité déclarée : ${profile.activity.label}
- Minutes d'activité déjà notées cette semaine : ${loggedMinutes ?? 0}
- Préférences alimentaires : ${prefs.isEmpty ? 'aucune' : prefs}

Décide à partir de tout le contexte, pas d'un seul seuil.
Réponds avec ce JSON :
{
  "name": "nom court du profil",
  "explanation": "2 phrases en français qui citent le contexte",
  "goalType": "lose" | "maintain" | "gain",
  "weeklyKg": nombre signé, négatif pour une perte,
  "kcal": calories quotidiennes proposées,
  "targetWeightKg": poids cible,
  "targetDate": "YYYY-MM-DD"
}
''');
    return fromJson(json, startWeightKg: weight, now: today);
  }

  static ProfileInsight fromJson(
    Map<String, dynamic> json, {
    required double startWeightKg,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final type = _goalType(GeminiJson.text(json['goalType']));
    final weekly = GeminiJson.number(json['weeklyKg']);
    final kcal = GeminiJson.number(json['kcal']);
    final target = GeminiJson.number(json['targetWeightKg'], startWeightKg);
    final date = DateTime.tryParse(GeminiJson.text(json['targetDate'])) ??
        today.add(const Duration(days: 84));
    final name = GeminiJson.text(json['name']);
    final explanation = GeminiJson.text(json['explanation']);
    if (name.isEmpty || explanation.isEmpty || kcal < 800 || kcal > 6000) {
      throw Exception('Analyse de profil incomplète');
    }
    return ProfileInsight(
      name: name,
      explanation: explanation,
      suggestedType: type,
      weeklyKg: weekly,
      kcal: kcal,
      goal: Goal(
        type: type,
        startWeightKg: startWeightKg,
        targetWeightKg: target,
        targetDate: date,
      ),
    );
  }

  static GoalType _goalType(String raw) {
    final value = raw.toLowerCase();
    if (value.contains('gain') || value.contains('prise')) return GoalType.gain;
    if (value.contains('maintain') || value.contains('maintien')) {
      return GoalType.maintain;
    }
    return GoalType.lose;
  }
}
