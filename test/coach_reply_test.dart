import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/features/weight/coach_service.dart';

void main() {
  const facts = CoachFacts(
    weightKg: 74.2,
    goalLabel: 'Perte de poids',
    targetKg: 70,
    kcalTarget: 1800,
    proteinTargetG: 120,
    kcalToday: 900,
    proteinTodayG: 40,
    mealCount: 1,
    activityMinutes: 0,
  );

  test('the fallback opening still uses the real weigh-in and calories', () {
    final text = coachGreeting(facts);
    expect(text, contains('74.2 kg'));
    expect(text, contains('900'));
    expect(text, contains('40 g'));
  });
}
