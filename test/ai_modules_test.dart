import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/core/gemini_json.dart';
import 'package:main_app/features/meals/meal_suggestions.dart';
import 'package:main_app/features/weight/activity_suggester.dart';
import 'package:main_app/features/weight/goal.dart';
import 'package:main_app/features/weight/profile_insight.dart';
import 'package:main_app/features/weight/training_program.dart';
import 'package:main_app/features/weight/weekly_review.dart';
import 'package:main_app/features/weight/weight_entry.dart';
import 'package:main_app/features/weight/weight_forecast.dart';

void main() {
  test('OpenAI JSON unwraps a chat completion payload', () {
    final json = GeminiJson.decodeObject('''
{
  "choices": [
    {"message": {"content": "{\\"name\\":\\"Actif\\",\\"kcal\\":1700}"}}
  ]
}
''');
    expect(json['name'], 'Actif');
    expect(json['kcal'], 1700);
  });

  test('a profile answer becomes a goal the user can validate', () {
    final insight = ProfileInsight.fromJson(
      {
        'name': 'Actif régulier',
        'explanation': 'Le contexte montre une activité modérée.',
        'goalType': 'lose',
        'weeklyKg': -0.4,
        'kcal': 1680,
        'targetWeightKg': 64,
        'targetDate': '2027-03-12',
      },
      startWeightKg: 70,
      now: DateTime(2026, 12, 18),
    );
    expect(insight.suggestedType, GoalType.lose);
    expect(insight.goal.targetWeightKg, 64);
    expect(insight.kcal, 1680);
  });

  test('a forecast answer keeps the weigh-in series for the chart', () {
    final forecast = WeightForecast.fromJson(
      {
        'kgPerWeek': -0.4,
        'rapidLoss': false,
        'headline': 'Objectif atteignable au rythme actuel.',
        'paceLabel': '−0,4 kg/sem',
        'reachesGoalOn': '2027-02-20',
        'lineStartKg': 80,
        'lineEndKg': 79.2,
      },
      actual: [
        WeightEntry(id: 'a', weightKg: 80, date: DateTime(2026, 12, 3)),
        WeightEntry(id: 'b', weightKg: 79.2, date: DateTime(2026, 12, 17)),
      ],
    );
    expect(forecast.rapidLoss, isFalse);
    expect(forecast.actual, hasLength(2));
    expect(forecast.reachesGoalOn, DateTime(2027, 2, 20));
  });

  test('a suggested meal keeps the foods OpenAI returned', () {
    final meal = MealSuggestions.fromJson(
      {
        'title': 'Lentilles et légumes',
        'reason': 'Il reste assez de calories et le profil est végétarien.',
        'mealType': 'Déjeuner',
        'foods': [
          {
            'name': 'Lentilles',
            'quantity_g': 180,
            'calories': 210,
            'protein': 16,
            'carbs': 36,
            'fat': 1,
          },
        ],
      },
      fallbackType: 'Déjeuner',
    );
    expect(meal, isNotNull);
    expect(meal!.foods.single.name, 'Lentilles');
    expect(meal.calories, 210);
  });

  test('a weekly program accepts French activity names', () {
    final program = TrainingProgram.fromJson({
      'weekOfMonth': 3,
      'reason': 'Adapté au contexte de la semaine.',
      'sessions': [
        {
          'weekday': 1,
          'type': 'Marche',
          'intensity': 'Modérée',
          'minutes': 30,
        },
      ],
    });
    expect(program.sessions.single.type.name, 'walking');
    expect(program.calories(70), greaterThan(0));
  });

  test('today suggestions stay empty when OpenAI proposes none', () {
    expect(ActivitySuggester.fromJson({'suggestions': []}), isEmpty);
  });

  test('the weekly review uses the badges OpenAI chose', () {
    final review = WeeklyReview.fromJson({
      'body': 'Deux jours de journal et 30 minutes notées.',
      'badges': [
        {'label': 'Pesée', 'earned': true},
        {'label': 'Journal', 'earned': false},
      ],
    });
    expect(review.body, contains('30 minutes'));
    expect(review.badges.first.earned, isTrue);
    expect(review.badges.last.earned, isFalse);
  });
}
