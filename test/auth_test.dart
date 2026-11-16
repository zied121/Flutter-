import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/core/app_session.dart';
import 'package:main_app/core/local_database.dart';
import 'package:main_app/features/auth/auth_repository.dart';
import 'package:main_app/features/meals/data/database_helper.dart';
import 'package:main_app/features/meals/models/meal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late AuthRepository auth;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('nutrilens_auth_');
    localDatabaseDirectoryOverride = tempDir.path;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() {
    auth = AuthRepository();
    AppSession.userId = null;
  });

  test('signup then sign-in accepts the same password', () async {
    final created = await auth.signUp(
      name: 'Lina',
      email: 'Lina@Example.com',
      password: 'motdepasse',
    );
    expect(created.email, 'lina@example.com');
    expect(created.isAdmin, isFalse);

    final signedIn = await auth.signIn(
      email: 'LINA@example.com',
      password: 'motdepasse',
    );
    expect(signedIn.id, created.id);
    expect(signedIn.isAdmin, isFalse);
  });

  test('only the shop admin account can manage the store', () async {
    final admin = await auth.signIn(
      email: ShopAdmin.email,
      password: ShopAdmin.password,
    );
    expect(admin.isAdmin, isTrue);

    final customer = await auth.signUp(
      name: 'Client',
      email: 'client@example.com',
      password: 'motdepasse',
    );
    expect(customer.isAdmin, isFalse);
    expect(
      (await auth.signIn(
        email: customer.email,
        password: 'motdepasse',
      )).isAdmin,
      isFalse,
    );
    await expectLater(
      auth.signUp(name: 'Faux', email: ShopAdmin.email, password: 'motdepasse'),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'google opens the same account and can link an existing email',
    () async {
      final created = await auth.signInWithGoogle(
        googleId: 'google-lina',
        email: 'Lina.Google@example.com',
        name: 'Lina Google',
      );
      expect(created.isAdmin, isFalse);
      final again = await auth.signInWithGoogle(
        googleId: 'google-lina',
        email: 'lina.google@example.com',
        name: 'Lina Google',
      );
      expect(again.id, created.id);

      final local = await auth.signUp(
        name: 'Noah',
        email: 'noah.google@example.com',
        password: 'motdepasse',
      );
      final linked = await auth.signInWithGoogle(
        googleId: 'google-noah',
        email: 'noah.google@example.com',
        name: 'Noah',
      );
      expect(linked.id, local.id);
      expect(
        (await auth.signIn(email: local.email, password: 'motdepasse')).id,
        local.id,
      );

      await expectLater(
        auth.signInWithGoogle(
          googleId: 'google-admin',
          email: ShopAdmin.email,
          name: 'Admin',
        ),
        throwsA(isA<AuthException>()),
      );
    },
  );

  test('a forgotten password can be replaced on this device', () async {
    await auth.signUp(
      name: 'Lina',
      email: 'lina.reset@example.com',
      password: 'motdepasse',
    );

    final reset = await auth.resetPassword(
      email: 'LINA.RESET@example.com',
      password: 'nouveauMot',
    );
    expect(reset.email, 'lina.reset@example.com');

    await expectLater(
      auth.signIn(email: reset.email, password: 'motdepasse'),
      throwsA(isA<AuthException>()),
    );
    final signedIn = await auth.signIn(
      email: reset.email,
      password: 'nouveauMot',
    );
    expect(signedIn.id, reset.id);

    await expectLater(
      auth.resetPassword(email: 'inconnu@example.com', password: 'nouveauMot'),
      throwsA(isA<AuthException>()),
    );
  });

  test('a wrong password and a duplicate email are rejected', () async {
    final noah = await auth.signUp(
      name: 'Noah',
      email: 'noah@example.com',
      password: 'motdepasse',
    );
    expect(noah.isAdmin, isFalse);
    await expectLater(
      auth.signIn(email: 'noah@example.com', password: 'mauvais'),
      throwsA(isA<AuthException>()),
    );
    await expectLater(
      auth.signUp(
        name: 'Autre',
        email: 'noah@example.com',
        password: 'motdepasse',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('two accounts do not share the meal journal', () async {
    final first = await auth.signUp(
      name: 'Lina',
      email: 'lina.journal@example.com',
      password: 'motdepasse',
    );
    final second = await auth.signUp(
      name: 'Noah',
      email: 'noah.journal@example.com',
      password: 'motdepasse',
    );

    AppSession.userId = first.id;
    await DatabaseHelper.instance.insertMeal(
      Meal(userId: first.id, date: '2026-11-15', type: 'Dîner'),
    );

    AppSession.userId = second.id;
    expect(
      await DatabaseHelper.instance.getMealsByDate('2026-11-15', second.id),
      isEmpty,
    );

    AppSession.userId = first.id;
    expect(
      await DatabaseHelper.instance.getMealsByDate('2026-11-15', first.id),
      hasLength(1),
    );
  });
}
