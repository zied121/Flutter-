import '../../core/gemini_json.dart';
import '../weight/goal.dart';
import 'activity_type.dart';
import 'training_program.dart';

class Suggestion {
  final ActivityType type;
  final Intensity intensity;
  final int minutes;
  final String reason;
  const Suggestion(this.type, this.intensity, this.minutes, this.reason);
}

class ActivitySuggester {
  static Future<List<Suggestion>> suggest({
    GoalType? goal,
    required int weekEqMinutes,
    required int todayMinutes,
    required Set<ActivityType> doneThisWeek,
    required Set<ActivityType> doneToday,
    required int strengthSessions,
    required double weightKg,
  }) async {
    final json = await GeminiJson.object('''
Propose les activités utiles pour aujourd'hui.

Objectif : ${goal?.label ?? 'non défini'}
Poids : $weightKg kg
Minutes cette semaine : $weekEqMinutes
Minutes déjà faites aujourd'hui : $todayMinutes
Séances de renforcement cette semaine : $strengthSessions
Déjà fait cette semaine : ${doneThisWeek.isEmpty ? 'rien' : doneThisWeek.map((t) => t.label).join(', ')}
Déjà fait aujourd'hui : ${doneToday.isEmpty ? 'rien' : doneToday.map((t) => t.label).join(', ')}

Tiens compte de ce qui est déjà fait. Propose 0 à 3 activités.
Si la journée est déjà très chargée, tu peux ne rien proposer.
Types : walking, running, cycling, swimming, strength, yoga, hiit, football, other.
Intensités : low, moderate, high.
Réponds avec ce JSON :
{
  "suggestions": [
    {"type": "walking", "intensity": "moderate", "minutes": 30, "reason": "..."}
  ]
}
''');
    return fromJson(json);
  }

  static List<Suggestion> fromJson(Map<String, dynamic> json) {
    final raw = json['suggestions'];
    if (raw is! List) return const [];
    final out = <Suggestion>[];
    for (final item in raw) {
      final map = Map<String, dynamic>.from(item as Map);
      final minutes = GeminiJson.number(map['minutes']).round();
      if (minutes <= 0) continue;
      final parsed = TrainingProgram.fromJson({
        'sessions': [map],
        'reason': 'x',
        'weekOfMonth': 1,
      });
      final session = parsed.sessions.first;
      out.add(
        Suggestion(
          session.type,
          session.intensity,
          session.minutes,
          GeminiJson.text(map['reason']),
        ),
      );
    }
    return out;
  }
}
