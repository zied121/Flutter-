import 'package:flutter/foundation.dart';

import '../../core/app_session.dart';
import 'club_repository.dart';
import 'models.dart';

class ClubProvider extends ChangeNotifier {
  ClubProvider(this._repo);

  final ClubRepository _repo;

  List<FitnessCourse> courses = [];
  bool loading = true;

  List<FitnessCourse> catalog({String? category, String? level}) {
    return courses.where((course) {
      if (!course.active) return false;
      if (category != null && course.category != category) return false;
      if (level != null && course.level != level) return false;
      return true;
    }).toList();
  }

  Future<List<ClubMember>> membersOf(int courseId) => _repo.members(courseId);

  List<FitnessCourse> get joined =>
      courses.where((course) => course.joined).toList();

  Future<void> bindSession() async {
    courses = [];
    loading = AppSession.userId != null;
    notifyListeners();
    if (AppSession.userId == null) return;
    await _repo.ensureSeed();
    await refresh();
  }

  Future<void> refresh() async {
    final userId = AppSession.userId;
    if (userId == null) return;
    courses = await _repo.courses(userId: userId);
    loading = false;
    notifyListeners();
  }

  Future<void> join(int courseId, {required String userName}) async {
    await _repo.join(
      userId: signedInUserId,
      courseId: courseId,
      userName: userName,
    );
    await refresh();
  }

  Future<void> leave(int courseId) async {
    await _repo.leave(userId: signedInUserId, courseId: courseId);
    await refresh();
  }

  Future<void> saveCourse({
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
    await _repo.saveCourse(
      id: id,
      title: title,
      coach: coach,
      description: description,
      category: category,
      weekday: weekday,
      timeLabel: timeLabel,
      durationMin: durationMin,
      capacity: capacity,
      level: level,
      room: room,
      active: active,
    );
    await refresh();
  }

  Future<void> deleteCourse(int id) async {
    await _repo.deleteCourse(id);
    await refresh();
  }
}
