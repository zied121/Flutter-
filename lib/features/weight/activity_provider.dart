import 'package:flutter/foundation.dart';

import '../../core/app_session.dart';
import 'activity_log.dart';
import 'activity_repository.dart';
import 'activity_type.dart';

class ActivityProvider extends ChangeNotifier {
  final ActivityRepository _repo;
  ActivityProvider(this._repo);

  static const weeklyTarget = 150; // minutes, repère OMS

  DateTime _day = DateTime.now();
  List<ActivityLog> _week = [];
  int _todayMinutes = 0;
  bool _loading = false;

  DateTime get selectedDay => _day;
  bool get loading => _loading;

  bool get isToday {
    final n = DateTime.now();
    return _day.year == n.year && _day.month == n.month && _day.day == n.day;
  }

  DateTime get _weekStart =>
      DateTime(_day.year, _day.month, _day.day - (_day.weekday - 1));

  List<ActivityLog> get dayItems => _week
      .where(
        (a) =>
            a.date.year == _day.year &&
            a.date.month == _day.month &&
            a.date.day == _day.day,
      )
      .toList();

  int get dayMinutes => dayItems.fold(0, (s, a) => s + a.durationMin);
  int get todayMinutes => _todayMinutes;
  double get dayKcal => dayItems.fold(0.0, (s, a) => s + a.kcal);
  int get weekMinutes => _week.fold(0, (s, a) => s + a.durationMin);
  double get weekKcal => _week.fold(0.0, (s, a) => s + a.kcal);

  /// Les minutes intenses comptent double (règle OMS).
  int get weekEquivalentMinutes => _week.fold(
    0,
    (s, a) =>
        s + (a.intensity == Intensity.high ? a.durationMin * 2 : a.durationMin),
  );

  int get strengthSessions =>
      _week.where((a) => a.type == ActivityType.strength).length;

  Set<ActivityType> get typesThisWeek => _week.map((a) => a.type).toSet();
  Set<ActivityType> get typesToday => dayItems.map((a) => a.type).toSet();

  Future<void> bindSession() async {
    _week = [];
    _todayMinutes = 0;
    if (AppSession.userId == null) {
      _loading = false;
      notifyListeners();
      return;
    }
    await load();
  }

  Future<void> load() async {
    if (AppSession.userId == null) return;
    _loading = true;
    notifyListeners();
    final start = _weekStart;
    final end = DateTime(start.year, start.month, start.day + 7);
    _week = await _repo.getRange(start, end);
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayLogs = await _repo.getRange(
      todayStart,
      todayStart.add(const Duration(days: 1)),
    );
    _todayMinutes = todayLogs.fold(0, (sum, log) => sum + log.durationMin);
    _loading = false;
    notifyListeners();
  }

  Future<void> changeDay(DateTime d) async {
    _day = d;
    await load();
  }

  Future<void> add(ActivityLog a) async {
    await _repo.add(a);
    await load();
  }

  Future<void> update(ActivityLog a) async {
    await _repo.update(a);
    await load();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    await load();
  }
}
