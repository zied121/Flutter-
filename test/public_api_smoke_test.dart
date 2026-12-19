import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/features/meals/data/food_search_api.dart';
import 'package:main_app/features/meals/data/meal_db_api.dart';
import 'package:main_app/features/weight/coach_service.dart';

void main() {
  test('coach uses the shared OpenAI key and still answers', () async {
    final service = CoachService();
    expect(service.hasCredentials, isTrue);
    final result = await service.chat(
      contextSummary: 'Poids actuel : 80.0 kg.',
      facts: const CoachFacts(weightKg: 80),
      history: const [],
      userMessage: "Donne-moi un plan d'action sur 7 jours",
    );
    expect(result.responseText.toLowerCase(), contains('plan'));
    expect(result.sources, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 50)));

  test('Open Food Facts returns public data for riz', () async {
    final products = await FoodSearchApi.search('riz');
    expect(products, isNotEmpty);
    expect(products.first.kcal100, greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('TheMealDB test API returns a public recipe', () async {
    final recipes = await MealDbApi.search('chicken');
    expect(recipes, isNotEmpty);
    expect(recipes.first.name, isNotEmpty);
    expect(recipes.first.ingredients, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 50)));
}
