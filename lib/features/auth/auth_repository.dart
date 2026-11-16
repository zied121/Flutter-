import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/local_database.dart';
import 'password_hasher.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AppUser {
  final int id;
  final String name;
  final String email;
  final bool isAdmin;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.isAdmin,
  });
}

/// The only account allowed to manage the store.
class ShopAdmin {
  static const name = 'Admin boutique';
  static const email = 'admin@nutrilens.app';
  static const password = 'Admin1234';
}

class AuthRepository {
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final path = await appDatabasePath('accounts.db');
    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            salt TEXT NOT NULL,
            passwordHash TEXT NOT NULL,
            iterations INTEGER NOT NULL,
            isAdmin INTEGER NOT NULL DEFAULT 0,
            googleId TEXT
          )
        ''');
        await db.execute(
          'CREATE UNIQUE INDEX users_google_id ON users(googleId) WHERE googleId IS NOT NULL',
        );
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE users ADD COLUMN isAdmin INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE users ADD COLUMN googleId TEXT');
          await db.execute(
            'CREATE UNIQUE INDEX IF NOT EXISTS users_google_id ON users(googleId) WHERE googleId IS NOT NULL',
          );
        }
      },
    );
    await _ensureShopAdmin(_db!);
    return _db!;
  }

  Future<void> _ensureShopAdmin(Database db) async {
    await db.update('users', {'isAdmin': 0});
    final existing = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [ShopAdmin.email],
    );
    if (existing.isEmpty) {
      final salt = PasswordHasher.newSalt();
      await db.insert('users', {
        'name': ShopAdmin.name,
        'email': ShopAdmin.email,
        'salt': base64Encode(salt),
        'passwordHash': PasswordHasher.hash(ShopAdmin.password, salt),
        'iterations': PasswordHasher.iterations,
        'isAdmin': 1,
      });
      return;
    }
    await db.update(
      'users',
      {'isAdmin': 1},
      where: 'email = ?',
      whereArgs: [ShopAdmin.email],
    );
  }

  Future<AppUser?> findById(int id) async {
    final rows = await (await _database).query(
      'users',
      columns: ['id', 'name', 'email', 'isAdmin'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return _userFrom(rows.first);
  }

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final db = await _database;
    final emailValue = email.trim().toLowerCase();
    if (emailValue == ShopAdmin.email) {
      throw const AuthException(
        'Cet e-mail est réservé au compte administrateur.',
      );
    }
    final salt = PasswordHasher.newSalt();
    final hash = PasswordHasher.hash(password, salt);
    try {
      final id = await db.insert('users', {
        'name': name.trim(),
        'email': emailValue,
        'salt': base64Encode(salt),
        'passwordHash': hash,
        'iterations': PasswordHasher.iterations,
        'isAdmin': 0,
      });
      return AppUser(
        id: id,
        name: name.trim(),
        email: emailValue,
        isAdmin: false,
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const AuthException('Un compte existe déjà avec cet e-mail.');
      }
      rethrow;
    }
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final rows = await (await _database).query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
    );
    const invalid = AuthException('E-mail ou mot de passe incorrect.');
    if (rows.isEmpty) throw invalid;
    final row = rows.first;
    final ok = PasswordHasher.verify(
      password: password,
      saltBase64: row['salt'] as String,
      hashBase64: row['passwordHash'] as String,
      rounds: row['iterations'] as int,
    );
    if (!ok) throw invalid;
    return _userFrom(row);
  }

  /// Replaces the password of an account already stored on this device.
  Future<AppUser> resetPassword({
    required String email,
    required String password,
  }) async {
    final db = await _database;
    final emailValue = email.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [emailValue],
    );
    if (rows.isEmpty) {
      throw const AuthException(
        'Aucun compte avec cet e-mail sur cet appareil.',
      );
    }
    final salt = PasswordHasher.newSalt();
    await db.update(
      'users',
      {
        'salt': base64Encode(salt),
        'passwordHash': PasswordHasher.hash(password, salt),
        'iterations': PasswordHasher.iterations,
      },
      where: 'email = ?',
      whereArgs: [emailValue],
    );
    return _userFrom(rows.first);
  }

  /// Opens the account linked to this Google user, or creates it.
  Future<AppUser> signInWithGoogle({
    required String googleId,
    required String email,
    required String name,
  }) async {
    final db = await _database;
    final googleValue = googleId.trim();
    final emailValue = email.trim().toLowerCase();
    if (googleValue.isEmpty || !emailValue.contains('@')) {
      throw const AuthException('Compte Google incomplet.');
    }
    if (emailValue == ShopAdmin.email) {
      throw const AuthException(
        'Cet e-mail est réservé au compte administrateur.',
      );
    }

    final byGoogle = await db.query(
      'users',
      where: 'googleId = ?',
      whereArgs: [googleValue],
    );
    if (byGoogle.isNotEmpty) return _userFrom(byGoogle.first);

    final byEmail = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [emailValue],
    );
    if (byEmail.isNotEmpty) {
      final row = byEmail.first;
      final linked = row['googleId'] as String?;
      if (linked != null && linked.isNotEmpty && linked != googleValue) {
        throw const AuthException(
          'Cet e-mail est déjà lié à un autre compte Google.',
        );
      }
      await db.update(
        'users',
        {'googleId': googleValue},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
      return _userFrom(row);
    }

    final trimmedName = name.trim();
    final displayName = trimmedName.length >= 2
        ? trimmedName
        : emailValue.split('@').first;
    final salt = PasswordHasher.newSalt();
    final id = await db.insert('users', {
      'name': displayName,
      'email': emailValue,
      'salt': base64Encode(salt),
      'passwordHash': PasswordHasher.hash(
        base64Encode(PasswordHasher.newSalt()),
        salt,
      ),
      'iterations': PasswordHasher.iterations,
      'isAdmin': 0,
      'googleId': googleValue,
    });
    return AppUser(
      id: id,
      name: displayName,
      email: emailValue,
      isAdmin: false,
    );
  }

  AppUser _userFrom(Map<String, Object?> row) => AppUser(
    id: row['id'] as int,
    name: row['name'] as String,
    email: row['email'] as String,
    isAdmin: (row['isAdmin'] as int? ?? 0) == 1,
  );
}
