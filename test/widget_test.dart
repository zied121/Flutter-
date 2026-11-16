import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:main_app/core/app_session.dart';
import 'package:main_app/core/local_database.dart';
import 'package:main_app/features/auth/auth_provider.dart';
import 'package:main_app/features/auth/auth_repository.dart';
import 'package:main_app/features/meals/data/database_helper.dart';
import 'package:main_app/features/meals/meal_helpers.dart';
import 'package:main_app/features/meals/models/meal.dart';
import 'package:main_app/features/weight/weight_repository.dart';
import 'package:main_app/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('nutrilens_ui_');
    localDatabaseDirectoryOverride = tempDir.path;
    await bootstrapLocalDatabase();
    await initializeDateFormatting('fr');
    await initializeDateFormatting('fr_FR');
  });

  test('meal labels and formatting stay available', () {
    expect(mealEmoji('Petit-déj'), '🌅');
    expect(mealEmoji('Goûter'), '🍎');
    expect(foodEmoji('Inconnu'), '🍽️');
    expect(fmt(12), '12');
    expect(fmt(12.5), '12.5');
    expect(goalKcal, 2000);
    expect(mealTypes, contains(defaultType()));
  });

  testWidgets('weight database opens under the widget binding', (tester) async {
    AppSession.userId = 1;
    final entries = await tester.runAsync(() async {
      return SqliteWeightRepository().getAllEntries().timeout(
        const Duration(seconds: 5),
      );
    });
    expect(entries, isEmpty);
  });

  testWidgets('shell opens every section from both projects', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> flush() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    }

    final auth = AuthProvider(AuthRepository());
    await auth.restore();
    await tester.pumpWidget(NutriLensApp(auth: auth));
    await flush();

    await tester.enterText(find.byKey(const Key('auth-name')), 'Lina');
    await tester.enterText(find.byKey(const Key('auth-email')), 'lina@example.com');
    await tester.enterText(find.byKey(const Key('auth-password')), 'motdepasse');
    await tester.enterText(find.byKey(const Key('auth-confirm')), 'motdepasse');
    await tester.tap(find.widgetWithText(FilledButton, 'Créer un compte'));
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pump();
      if (find.widgetWithText(FloatingActionButton, 'Repas').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.textContaining('Objectif par défaut : 2000 kcal'), findsOneWidget);
    expect(find.widgetWithText(FloatingActionButton, 'Repas'), findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Repas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Ajout manuel'));
    await flush();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final meals = await DatabaseHelper.instance.getMealsByDate(today, localUserId);
    expect(meals, hasLength(1));

    await tester.tap(find.text('Poids'));
    await flush();
    expect(find.text('Mon poids'), findsWidgets);

    await tester.tap(find.text('Objectifs'));
    await flush();
    expect(find.text('Objectifs nutrition'), findsOneWidget);
    expect(find.text('Profil incomplet'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await flush();
    expect(find.text('Mon objectif de poids'), findsOneWidget);

    await tester.tap(find.text('Activité'));
    await flush();
    expect(find.text('Activité'), findsWidgets);

    await tester.tap(find.text('Coach'));
    await flush();
    expect(find.textContaining('coach NutriLens'), findsOneWidget);

    await tester.tap(find.text('Repas'));
    await flush();
    expect(find.widgetWithText(FloatingActionButton, 'Repas'), findsOneWidget);
  });
}
