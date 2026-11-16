import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/core/app_session.dart';
import 'package:main_app/core/local_database.dart';
import 'package:main_app/features/meals/data/database_helper.dart';
import 'package:main_app/features/meals/models/food_item.dart';
import 'package:main_app/features/meals/models/meal.dart';
import 'package:main_app/features/weight/goal.dart';
import 'package:main_app/features/weight/nutrition_calculation.dart';
import 'package:main_app/features/weight/user_profile.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const profile = UserProfile(
    sex: Sex.male,
    age: 30,
    heightCm: 180,
    activity: ActivityLevel.light,
  );

  test('Mifflin-St Jeor matches the expected male BMR', () {
    // 10*80 + 6.25*180 - 5*30 + 5 = 1780
    expect(NutritionCalculator.bmr(profile, 80), 1780);
  });

  test('a maintain goal keeps intake at TDEE', () {
    final targets = NutritionCalculator.compute(
      profile: profile,
      weightKg: 80,
      goalType: GoalType.maintain,
    );
    expect(targets.kcal, closeTo(1780 * 1.375, 0.01));
    expect(targets.warning, isNull);
    expect(targets.proteinG, closeTo(1.4 * 80, 0.01));
  });

  test('personalized targets stay empty until profile, weight, and goal exist', () {
    final goal = Goal(
      type: GoalType.lose,
      startWeightKg: 80,
      targetWeightKg: 75,
      targetDate: DateTime.now().add(const Duration(days: 90)),
    );
    expect(
      resolveNutritionTargets(profile: null, weightKg: 80, goal: goal),
      isNull,
    );
    expect(
      resolveNutritionTargets(profile: profile, weightKg: null, goal: goal),
      isNull,
    );
    expect(
      resolveNutritionTargets(profile: profile, weightKg: 80, goal: null),
      isNull,
    );
    expect(
      resolveNutritionTargets(profile: profile, weightKg: 80, goal: goal),
      isNotNull,
    );
  });

  test('calorie floor stops an aggressive loss goal', () {
    final targets = NutritionCalculator.compute(
      profile: profile,
      weightKg: 80,
      goalType: GoalType.lose,
      targetWeightKg: 50,
      targetDate: DateTime.now().add(const Duration(days: 7)),
    );
    expect(targets.kcal, greaterThanOrEqualTo(1500));
    expect(targets.warning, isNotNull);
  });

  test('meal journal round-trips a food item', () async {
    final dir = await Directory.systemTemp.createTemp('nutrilens_meals_');
    localDatabaseDirectoryOverride = dir.path;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    AppSession.userId = 1;
    final helper = DatabaseHelper.instance;
    final mealId = await helper.insertMeal(
      Meal(date: '2026-11-15', type: 'Déjeuner'),
    );
    await helper.insertFood(FoodItem(
      mealId: mealId,
      name: 'Riz',
      quantityG: 150,
      calories: 195,
      protein: 4,
      carbs: 42,
      fat: 0.5,
    ));

    final meals = await helper.getMealsByDate('2026-11-15', localUserId);
    expect(meals, hasLength(1));
    expect(meals.single.meal.type, 'Déjeuner');
    expect(meals.single.items.single.name, 'Riz');
    expect(meals.single.totalCalories, 195);

    await helper.deleteMeal(mealId);
    expect(await helper.getMealsByDate('2026-11-15', localUserId), isEmpty);
  });
}
