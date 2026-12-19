import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:main_app/core/local_database.dart';
import 'package:main_app/features/club/club_repository.dart';
import 'package:main_app/features/club/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('the next session skips a class that already started today', () {
    const course = FitnessCourse(
      id: 1,
      title: 'HIIT du soir',
      coach: 'Inès',
      description: 'Intervalles',
      category: 'HIIT',
      weekday: 'Lundi et mercredi',
      timeLabel: '18:30',
      durationMin: 45,
      capacity: 12,
      level: 'Intermédiaire',
      room: 'Salle énergie',
      active: true,
      enrolled: 0,
      joined: false,
    );
    final mondayEvening = DateTime(2026, 11, 16, 19);
    expect(nextSessionLabel(course, mondayEvening), 'Mercredi · 18:30');
    expect(
      nextSessionLabel(course, DateTime(2026, 11, 16, 12)),
      "Aujourd'hui · 18:30",
    );
  });

  late ClubRepository club;

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('nutrilens_club_');
    localDatabaseDirectoryOverride = tempDir.path;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    club = ClubRepository();
  });

  test('a member can join a course until it is full', () async {
    await club.ensureSeed();
    final course = (await club.courses(userId: 1))
        .firstWhere((item) => item.title == 'Cross training');
    expect(course.capacity, 8);
    expect(course.spotsLeft, 8);

    await club.join(userId: 1, courseId: course.id, userName: 'Lina');
    final joined = (await club.courses(userId: 1))
        .firstWhere((item) => item.id == course.id);
    expect(joined.joined, isTrue);
    expect(joined.spotsLeft, 7);

    await expectLater(
      club.join(userId: 1, courseId: course.id),
      throwsA(isA<ClubException>()),
    );

    for (var userId = 2; userId <= 8; userId++) {
      await club.join(userId: userId, courseId: course.id);
    }
    await expectLater(
      club.join(userId: 9, courseId: course.id),
      throwsA(isA<ClubException>()),
    );

    await club.leave(userId: 8, courseId: course.id);
    await club.join(userId: 9, courseId: course.id);
    final after = (await club.courses(userId: 9))
        .firstWhere((item) => item.id == course.id);
    expect(after.joined, isTrue);
    expect(after.spotsLeft, 0);

    final roster = await club.members(course.id);
    expect(roster, hasLength(8));
    expect(roster.first.name, 'Lina');
  });

  test('a course with members cannot be deleted', () async {
    await club.ensureSeed();
    final course = (await club.courses(userId: 30))
        .firstWhere((item) => item.title == 'Yoga doux');
    if (!course.joined && !course.isFull) {
      await club.join(userId: 30, courseId: course.id);
    }
    await expectLater(
      club.deleteCourse(course.id),
      throwsA(isA<ClubException>()),
    );

    final id = await club.saveCourse(
      title: 'Pilates',
      coach: 'Nora',
      description: 'Gainage et respiration, tapis fourni au club.',
      category: 'Yoga',
      weekday: 'Dimanche',
      timeLabel: '09:00',
      durationMin: 40,
      capacity: 10,
      level: 'Débutant',
      room: 'Studio calme',
      active: true,
    );
    await club.deleteCourse(id);
    expect(
      (await club.courses(userId: 3)).where((item) => item.id == id),
      isEmpty,
    );
  });

  test('the club catalog is not seeded twice', () async {
    await club.ensureSeed();
    await club.ensureSeed();
    expect(await club.courses(userId: 1), hasLength(6));
  });
}
