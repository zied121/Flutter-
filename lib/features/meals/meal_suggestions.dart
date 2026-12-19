import '../../core/gemini_json.dart';
import '../weight/user_profile.dart';
import 'models/detected_food.dart';

class SuggestedMeal {
  final String title;
  final String reason;
  final String mealType;
  final List<DetectedFood> foods;

  const SuggestedMeal({
    required this.title,
    required this.reason,
    required this.mealType,
    required this.foods,
  });

  int get calories => foods.fold(0, (sum, food) => sum + food.calories);

  double get protein => foods.fold(0.0, (sum, food) => sum + food.protein);
}

class MealSuggestions {
  static Future<SuggestedMeal?> suggest({
    required String mealType,
    required int remainingKcal,
    required Set<FoodPreference> preferences,
    List<String> eatenToday = const [],
  }) async {
    if (remainingKcal <= 0) return null;
    final prefs = preferences.map((p) => p.label).join(', ');
    final eaten = eatenToday.isEmpty ? 'rien de noté' : eatenToday.join(', ');
    final json = await GeminiJson.object('''
Propose un seul repas pour cette personne.

Type de repas attendu : $mealType
Calories encore disponibles aujourd'hui : $remainingKcal
Préférences : ${prefs.isEmpty ? 'aucune' : prefs}
Déjà mangé aujourd'hui : $eaten

Le repas doit coller au contexte : calories restantes, préférences, et ce qui a déjà été mangé.
Réponds avec ce JSON :
{
  "title": "nom du repas",
  "reason": "pourquoi ce repas, en une phrase",
  "mealType": "$mealType",
  "foods": [
    {"name":"...","quantity_g":0,"calories":0,"protein":0,"carbs":0,"fat":0}
  ]
}
Noms en français.
''');
    return fromJson(json, fallbackType: mealType);
  }

  static SuggestedMeal? fromJson(
    Map<String, dynamic> json, {
    required String fallbackType,
  }) {
    final title = GeminiJson.text(json['title']);
    final foodsJson = json['foods'];
    if (title.isEmpty || foodsJson is! List || foodsJson.isEmpty) return null;
    final foods = foodsJson.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      return DetectedFood(
        name: GeminiJson.text(map['name']),
        quantityG: GeminiJson.number(map['quantity_g']),
        calories: GeminiJson.number(map['calories']).round(),
        protein: GeminiJson.number(map['protein']),
        carbs: GeminiJson.number(map['carbs']),
        fat: GeminiJson.number(map['fat']),
      );
    }).where((food) => food.name.isNotEmpty).toList();
    if (foods.isEmpty) return null;
    final reason = GeminiJson.text(json['reason']);
    return SuggestedMeal(
      title: title,
      reason: reason.isEmpty ? 'Proposé par OpenAI à partir de votre journée.' : reason,
      mealType: GeminiJson.text(json['mealType']).isEmpty
          ? fallbackType
          : GeminiJson.text(json['mealType']),
      foods: foods,
    );
  }
}
