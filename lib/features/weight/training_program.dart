import '../../core/gemini_json.dart';
import 'activity_type.dart';
import 'goal.dart';

class PlannedSession {
  final int weekday;
  final ActivityType type;
  final Intensity intensity;
  final int minutes;

  const PlannedSession({
    required this.weekday,
    required this.type,
    required this.intensity,
    required this.minutes,
  });

  String get weekdayLabel => switch (weekday) {
    1 => 'Lun',
    2 => 'Mar',
    3 => 'Mer',
    4 => 'Jeu',
    5 => 'Ven',
    6 => 'Sam',
    _ => 'Dim',
  };
}

class TrainingProgram {
  final int weekOfMonth;
  final String reason;
  final List<PlannedSession> sessions;

  const TrainingProgram({
    required this.weekOfMonth,
    required this.reason,
    required this.sessions,
  });

  int calories(double weightKg) => sessions.fold(
    0,
    (sum, session) =>
        sum +
        estimateKcal(
          type: session.type,
          intensity: session.intensity,
          minutes: session.minutes,
          weightKg: weightKg,
        ).round(),
  );

  static Future<TrainingProgram> analyze({
    required String profileName,
    required String profileExplanation,
    required GoalType? goal,
    required double weightKg,
    required int weekMinutes,
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final json = await GeminiJson.object('''
Propose un programme d'entraînement pour la semaine en cours.

Date : ${today.toIso8601String().substring(0, 10)}
Profil OpenAI : $profileName
Lecture du profil : $profileExplanation
Objectif : ${goal?.label ?? 'non défini'}
Poids : $weightKg kg
Minutes déjà notées cette semaine : $weekMinutes

Adapte les séances à ce contexte. 3 à 5 séances.
Types autorisés : walking, running, cycling, swimming, strength, yoga, hiit, football, other.
Intensités : low, moderate, high.
weekday : 1 = lundi, 7 = dimanche.
Réponds avec ce JSON :
{
  "weekOfMonth": 1,
  "reason": "pourquoi ce programme, en une phrase",
  "sessions": [
    {"weekday": 1, "type": "walking", "intensity": "moderate", "minutes": 30}
  ]
}
''');
    return fromJson(json, now: today);
  }

  static TrainingProgram fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final raw = json['sessions'];
    if (raw is! List || raw.isEmpty) {
      throw Exception('Programme incomplet');
    }
    final sessions = <PlannedSession>[];
    for (final item in raw) {
      final map = Map<String, dynamic>.from(item as Map);
      final minutes = GeminiJson.number(map['minutes']).round();
      if (minutes <= 0) continue;
      sessions.add(
        PlannedSession(
          weekday: GeminiJson.number(map['weekday'], 1).round().clamp(1, 7),
          type: _type(GeminiJson.text(map['type'])),
          intensity: _intensity(GeminiJson.text(map['intensity'])),
          minutes: minutes.clamp(5, 180),
        ),
      );
    }
    if (sessions.isEmpty) throw Exception('Programme incomplet');
    final week = GeminiJson.number(
      json['weekOfMonth'],
      ((today.day - 1) ~/ 7) + 1,
    ).round();
    final reason = GeminiJson.text(json['reason']);
    return TrainingProgram(
      weekOfMonth: week < 1 ? 1 : week,
      reason: reason.isEmpty ? 'Programme proposé par OpenAI.' : reason,
      sessions: sessions,
    );
  }

  static ActivityType _type(String raw) {
    final value = raw.toLowerCase();
    for (final type in ActivityType.values) {
      if (type.name == value || type.label.toLowerCase() == value) return type;
    }
    if (value.contains('marche') || value.contains('walk')) {
      return ActivityType.walking;
    }
    if (value.contains('course') || value.contains('run')) {
      return ActivityType.running;
    }
    if (value.contains('vélo') || value.contains('velo') || value.contains('cycl')) {
      return ActivityType.cycling;
    }
    if (value.contains('nata')) return ActivityType.swimming;
    if (value.contains('muscu') || value.contains('strength')) {
      return ActivityType.strength;
    }
    if (value.contains('yoga')) return ActivityType.yoga;
    if (value.contains('hiit')) return ActivityType.hiit;
    return ActivityType.other;
  }

  static Intensity _intensity(String raw) {
    final value = raw.toLowerCase();
    if (value.contains('high') || value.contains('intense')) {
      return Intensity.high;
    }
    if (value.contains('low') || value.contains('lég') || value.contains('leg')) {
      return Intensity.low;
    }
    return Intensity.moderate;
  }
}
