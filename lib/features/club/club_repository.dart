import 'package:sqflite/sqflite.dart';

import '../../core/local_database.dart';
import 'models.dart';

class ClubRepository {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final path = await appDatabasePath('club.db');
    _db = await openDatabase(
      path,
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE courses(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            coach TEXT NOT NULL,
            description TEXT NOT NULL,
            category TEXT NOT NULL,
            weekday TEXT NOT NULL,
            timeLabel TEXT NOT NULL,
            durationMin INTEGER NOT NULL,
            capacity INTEGER NOT NULL,
            level TEXT NOT NULL,
            room TEXT NOT NULL DEFAULT 'Salle principale',
            active INTEGER NOT NULL DEFAULT 1
          )
        ''');
        await db.execute('''
          CREATE TABLE enrollments(
            userId INTEGER NOT NULL,
            courseId INTEGER NOT NULL,
            userName TEXT NOT NULL DEFAULT '',
            joinedAt TEXT NOT NULL,
            PRIMARY KEY(userId, courseId),
            FOREIGN KEY(courseId) REFERENCES courses(id) ON DELETE CASCADE
          )
        ''');
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE courses ADD COLUMN room TEXT NOT NULL DEFAULT 'Salle principale'",
          );
          await db.execute(
            "ALTER TABLE enrollments ADD COLUMN userName TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
    return _db!;
  }

  Future<void> ensureSeed() async {
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM courses'),
    );
    if (count != 0) {
      await _assignKnownRooms(db);
      return;
    }
    const seed = [
      (
        title: 'HIIT du soir',
        coach: 'Inès Martin',
        description: 'Intervalles courts, burpees, squats et corde. Apportez une bouteille d\'eau.',
        category: 'HIIT',
        weekday: 'Lundi et mercredi',
        timeLabel: '18:30',
        durationMin: 45,
        capacity: 12,
        level: 'Intermédiaire',
        room: 'Salle énergie',
      ),
      (
        title: 'Yoga doux',
        coach: 'Samir Benali',
        description:
            'Souplesse, respiration et retour au calme. Tapis fourni au club.',
        category: 'Yoga',
        weekday: 'Mardi',
        timeLabel: '10:00',
        durationMin: 60,
        capacity: 15,
        level: 'Débutant',
        room: 'Studio calme',
      ),
      (
        title: 'Renfo full body',
        coach: 'Lina Costa',
        description: 'Renforcement avec haltères et poids du corps. Tous les groupes musculaires.',
        category: 'Renfo',
        weekday: 'Jeudi',
        timeLabel: '19:00',
        durationMin: 50,
        capacity: 10,
        level: 'Intermédiaire',
        room: 'Salle musculation',
      ),
      (
        title: 'Cardio boxing',
        coach: 'Malik Rossi',
        description: 'Échauffement, jeu de jambes et enchaînements sur sac. Gants prêtés sur place.',
        category: 'Cardio',
        weekday: 'Samedi',
        timeLabel: '11:00',
        durationMin: 45,
        capacity: 14,
        level: 'Débutant',
        room: 'Ring',
      ),
      (
        title: 'Mobilité midi',
        coach: 'Nora El Amrani',
        description: 'Hanches, dos et épaules. Une séance courte pour casser la journée assise.',
        category: 'Yoga',
        weekday: 'Vendredi',
        timeLabel: '12:30',
        durationMin: 30,
        capacity: 16,
        level: 'Débutant',
        room: 'Studio calme',
      ),
      (
        title: 'Cross training',
        coach: 'Adam Leroy',
        description: 'Circuit intense : rameur, kettlebell et gainage. Réservé aux habitués.',
        category: 'HIIT',
        weekday: 'Mercredi et vendredi',
        timeLabel: '07:00',
        durationMin: 50,
        capacity: 8,
        level: 'Avancé',
        room: 'Salle énergie',
      ),
    ];
    await db.transaction((txn) async {
      for (final course in seed) {
        await txn.insert('courses', {
          'title': course.title,
          'coach': course.coach,
          'description': course.description,
          'category': course.category,
          'weekday': course.weekday,
          'timeLabel': course.timeLabel,
          'durationMin': course.durationMin,
          'capacity': course.capacity,
          'level': course.level,
          'room': course.room,
          'active': 1,
        });
      }
    });
  }

  Future<void> _assignKnownRooms(Database db) async {
    const rooms = {
      'HIIT du soir': 'Salle énergie',
      'Yoga doux': 'Studio calme',
      'Renfo full body': 'Salle musculation',
      'Cardio boxing': 'Ring',
      'Mobilité midi': 'Studio calme',
      'Cross training': 'Salle énergie',
    };
    for (final entry in rooms.entries) {
      await db.update(
        'courses',
        {'room': entry.value},
        where: 'title = ? AND room = ?',
        whereArgs: [entry.key, 'Salle principale'],
      );
    }
  }

  Future<List<FitnessCourse>> courses({required int userId}) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT c.*,
        (SELECT COUNT(*) FROM enrollments e WHERE e.courseId = c.id) AS enrolled,
        EXISTS(
          SELECT 1 FROM enrollments e
          WHERE e.courseId = c.id AND e.userId = ?
        ) AS joined
      FROM courses c
      ORDER BY c.weekday, c.timeLabel, c.title
      ''',
      [userId],
    );
    return rows.map(_course).toList();
  }

  Future<List<ClubMember>> members(int courseId) async {
    final rows = await (await database).query(
      'enrollments',
      columns: ['userId', 'userName'],
      where: 'courseId = ?',
      whereArgs: [courseId],
      orderBy: 'joinedAt',
    );
    return [
      for (final row in rows)
        ClubMember(
          userId: row['userId'] as int,
          name: ((row['userName'] as String?) ?? '').trim().isEmpty
              ? 'Membre'
              : row['userName'] as String,
        ),
    ];
  }

  Future<void> join({
    required int userId,
    required int courseId,
    String userName = '',
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'courses',
        where: 'id = ?',
        whereArgs: [courseId],
      );
      if (rows.isEmpty) {
        throw const ClubException('Ce cours n\'existe plus.');
      }
      final course = rows.first;
      if ((course['active'] as int) != 1) {
        throw const ClubException('Ce cours n\'accepte plus d\'inscriptions.');
      }
      final taken =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM enrollments WHERE courseId = ?',
              [courseId],
            ),
          ) ??
          0;
      if (taken >= (course['capacity'] as int)) {
        throw const ClubException('Ce cours est complet.');
      }
      try {
        await txn.insert('enrollments', {
          'userId': userId,
          'courseId': courseId,
          'userName': userName.trim(),
          'joinedAt': DateTime.now().toIso8601String(),
        });
      } on DatabaseException catch (error) {
        if (error.isUniqueConstraintError()) {
          throw const ClubException('Vous êtes déjà inscrit à ce cours.');
        }
        rethrow;
      }
    });
  }

  Future<void> leave({required int userId, required int courseId}) async {
    final removed = await (await database).delete(
      'enrollments',
      where: 'userId = ? AND courseId = ?',
      whereArgs: [userId, courseId],
    );
    if (removed == 0) {
      throw const ClubException('Vous n\'êtes pas inscrit à ce cours.');
    }
  }

  Future<int> saveCourse({
    int? id,
    required String title,
    required String coach,
    required String description,
    required String category,
    required String weekday,
    required String timeLabel,
    required int durationMin,
    required int capacity,
    required String level,
    required String room,
    required bool active,
  }) async {
    if (durationMin < 15 || durationMin > 180) {
      throw const ClubException('La durée doit être entre 15 et 180 minutes.');
    }
    if (capacity < 1 || capacity > 40) {
      throw const ClubException('Le nombre de places doit être entre 1 et 40.');
    }
    final db = await database;
    final values = {
      'title': title.trim(),
      'coach': coach.trim(),
      'description': description.trim(),
      'category': category,
      'weekday': weekday.trim(),
      'timeLabel': timeLabel.trim(),
      'durationMin': durationMin,
      'capacity': capacity,
      'level': level,
      'room': room.trim().isEmpty ? 'Salle principale' : room.trim(),
      'active': active ? 1 : 0,
    };
    if (id == null) {
      return db.insert('courses', values);
    }
    final taken =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM enrollments WHERE courseId = ?',
            [id],
          ),
        ) ??
        0;
    if (capacity < taken) {
      throw ClubException(
        'Il y a déjà $taken inscrits. La capacité ne peut pas être plus basse.',
      );
    }
    await db.update('courses', values, where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<void> deleteCourse(int id) async {
    final db = await database;
    final taken =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM enrollments WHERE courseId = ?',
            [id],
          ),
        ) ??
        0;
    if (taken > 0) {
      throw const ClubException(
        'Des personnes sont inscrites. Fermez le cours au lieu de le supprimer.',
      );
    }
    await db.delete('courses', where: 'id = ?', whereArgs: [id]);
  }

  FitnessCourse _course(Map<String, Object?> row) => FitnessCourse(
    id: row['id'] as int,
    title: row['title'] as String,
    coach: row['coach'] as String,
    description: row['description'] as String,
    category: row['category'] as String,
    weekday: row['weekday'] as String,
    timeLabel: row['timeLabel'] as String,
    durationMin: row['durationMin'] as int,
    capacity: row['capacity'] as int,
    level: row['level'] as String,
    room: (row['room'] as String?)?.trim().isNotEmpty == true
        ? row['room'] as String
        : 'Salle principale',
    active: (row['active'] as int) == 1,
    enrolled: row['enrolled'] as int? ?? 0,
    joined: (row['joined'] as int? ?? 0) == 1,
  );
}
