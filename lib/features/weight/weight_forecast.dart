import '../../core/gemini_json.dart';
import 'goal.dart';
import 'weight_entry.dart';

class WeightForecast {
  final double kgPerWeek;
  final bool rapidLoss;
  final String headline;
  final String paceLabel;
  final DateTime? reachesGoalOn;
  final List<WeightEntry> actual;
  final double lineStartKg;
  final double lineEndKg;

  const WeightForecast({
    required this.kgPerWeek,
    required this.rapidLoss,
    required this.headline,
    required this.paceLabel,
    required this.reachesGoalOn,
    required this.actual,
    required this.lineStartKg,
    required this.lineEndKg,
  });

  static Future<WeightForecast?> analyze(
    List<WeightEntry> entries, {
    Goal? goal,
    DateTime? now,
  }) async {
    if (entries.length < 2) return null;
    final today = now ?? DateTime.now();
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    final lines = sorted
        .map(
          (e) =>
              '- ${e.date.toIso8601String().substring(0, 10)} : ${e.weightKg} kg'
              '${e.note == null || e.note!.isEmpty ? '' : ' (${e.note})'}',
        )
        .join('\n');
    final goalText = goal == null
        ? 'Aucun objectif enregistré.'
        : '${goal.type.label}, de ${goal.startWeightKg} kg à ${goal.targetWeightKg} kg avant le ${goal.targetDate.toIso8601String().substring(0, 10)}.';

    final json = await GeminiJson.object('''
Analyse ces pesées et produis une prévision.

Date du jour : ${today.toIso8601String().substring(0, 10)}
Objectif : $goalText
Pesées :
$lines

Juge le rythme à partir de toute la série, des dates et de l'objectif.
Si la perte te paraît trop rapide ou peu sûre, dis-le.
Réponds avec ce JSON :
{
  "kgPerWeek": nombre signé,
  "rapidLoss": true ou false,
  "headline": "phrase courte en français",
  "paceLabel": "ex. −0,4 kg/sem",
  "reachesGoalOn": "YYYY-MM-DD" ou null,
  "lineStartKg": poids de la droite au début de la série,
  "lineEndKg": poids de la droite à la fin de la série
}
''');
    return fromJson(json, actual: sorted);
  }

  static WeightForecast fromJson(
    Map<String, dynamic> json, {
    required List<WeightEntry> actual,
  }) {
    final headline = GeminiJson.text(json['headline']);
    final pace = GeminiJson.text(json['paceLabel']);
    if (headline.isEmpty || actual.length < 2) {
      throw Exception('Prévision incomplète');
    }
    final arrivalRaw = json['reachesGoalOn'];
    final arrival = arrivalRaw == null || '$arrivalRaw' == 'null'
        ? null
        : DateTime.tryParse('$arrivalRaw');
    final rapid = json['rapidLoss'] == true;
    return WeightForecast(
      kgPerWeek: GeminiJson.number(json['kgPerWeek']),
      rapidLoss: rapid,
      headline: headline,
      paceLabel: pace.isEmpty ? headline : pace,
      reachesGoalOn: rapid ? null : arrival,
      actual: actual,
      lineStartKg: GeminiJson.number(json['lineStartKg'], actual.first.weightKg),
      lineEndKg: GeminiJson.number(json['lineEndKg'], actual.last.weightKg),
    );
  }
}
