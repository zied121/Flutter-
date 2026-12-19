class ClubException implements Exception {
  final String message;
  const ClubException(this.message);

  @override
  String toString() => message;
}

const clubCategories = ['Cardio', 'Renfo', 'Yoga', 'HIIT'];
const clubLevels = ['Débutant', 'Intermédiaire', 'Avancé'];

class FitnessCourse {
  final int id;
  final String title;
  final String coach;
  final String description;
  final String category;
  final String weekday;
  final String timeLabel;
  final int durationMin;
  final int capacity;
  final String level;
  final String room;
  final bool active;
  final int enrolled;
  final bool joined;

  const FitnessCourse({
    required this.id,
    required this.title,
    required this.coach,
    required this.description,
    required this.category,
    required this.weekday,
    required this.timeLabel,
    required this.durationMin,
    required this.capacity,
    required this.level,
    required this.room,
    required this.active,
    required this.enrolled,
    required this.joined,
  });

  int get spotsLeft => (capacity - enrolled).clamp(0, capacity);
  bool get isFull => spotsLeft == 0;

  String get schedule => '$weekday · $timeLabel · $durationMin min';

  double get fill => capacity == 0 ? 0 : (enrolled / capacity).clamp(0, 1);
}

class ClubMember {
  final int userId;
  final String name;

  const ClubMember({required this.userId, required this.name});
}

const _dayNames = [
  '',
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

DateTime? nextSessionAt(FitnessCourse course, DateTime now) {
  final text = course.weekday.toLowerCase();
  final days = [
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      if (text.contains(_dayNames[day])) day,
  ];
  if (days.isEmpty) return null;
  final parts = course.timeLabel.split(':');
  final hour = int.tryParse(parts.first.trim()) ?? 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1].trim()) ?? 0 : 0;
  DateTime? soonest;
  for (final day in days) {
    var when = DateTime(now.year, now.month, now.day, hour, minute);
    var delta = (day - when.weekday) % 7;
    if (delta < 0) delta += 7;
    if (delta == 0 && !when.isAfter(now)) delta = 7;
    when = when.add(Duration(days: delta));
    if (soonest == null || when.isBefore(soonest)) soonest = when;
  }
  return soonest;
}

String nextSessionLabel(FitnessCourse course, DateTime now) {
  final when = nextSessionAt(course, now);
  if (when == null) return course.schedule;
  final clock =
      '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final delta = day.difference(today).inDays;
  final name = _dayNames[when.weekday];
  final prefix = switch (delta) {
    0 => "Aujourd'hui",
    1 => 'Demain',
    _ => name[0].toUpperCase() + name.substring(1),
  };
  return '$prefix · $clock';
}
