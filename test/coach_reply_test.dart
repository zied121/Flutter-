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

  test('the opening uses the real weigh-in and calories', () {
    final text = coachGreeting(facts);
    expect(text, contains('74.2 kg'));
    expect(text, contains('900'));
    expect(text, contains('40 g'));
  });

  test('a status question does not invent another weight', () {
    final text = localCoachReply(facts: facts, question: 'Où j\'en suis ?');
    expect(text, contains('74.2 kg'));
    expect(text, contains('70.0 kg'));
    expect(text, contains('900 kcal'));
    expect(text, isNot(contains('75')));
  });

  test('a dinner question mentions the protein still missing', () {
    final text = localCoachReply(
      facts: facts,
      question: 'Que manger ce soir ?',
    );
    expect(text, contains('80 g'));
  });
}
