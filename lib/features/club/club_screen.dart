import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import '../auth/sign_out_button.dart';
import 'club_admin_screen.dart';
import 'club_provider.dart';
import 'course_screen.dart';
import 'models.dart';
import 'my_courses_screen.dart';

class ClubScreen extends StatefulWidget {
  const ClubScreen({super.key});

  @override
  State<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends State<ClubScreen> {
  String? _category;
  String? _level;
  var _byWeek = false;

  @override
  Widget build(BuildContext context) {
    final club = context.watch<ClubProvider>();
    final isAdmin = context.watch<AuthProvider>().user?.isAdmin ?? false;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final courses = club.catalog(category: _category, level: _level);
    final upcoming = [...club.joined.where((course) => course.active)]
      ..sort((a, b) {
        final left = nextSessionAt(a, now);
        final right = nextSessionAt(b, now);
        if (left == null) return 1;
        if (right == null) return -1;
        return left.compareTo(right);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club'),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Gérer les cours',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ClubAdminScreen()),
              ),
            ),
          IconButton(
            tooltip: 'Mes cours',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyCoursesScreen()),
            ),
            icon: Badge(
              isLabelVisible: club.joined.isNotEmpty,
              label: Text('${club.joined.length}'),
              child: const Icon(Icons.event_available_outlined),
            ),
          ),
          const SignOutButton(),
        ],
      ),
      body: club.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (isAdmin)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(
                          Icons.admin_panel_settings_outlined,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      title: const Text(
                        'Gérer les cours',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'Créer, modifier et fermer les séances',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ClubAdminScreen(),
                        ),
                      ),
                    ),
                  ),
                Text(
                  'Cours collectifs. Choisissez une séance et inscrivez-vous.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (upcoming.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: Icon(
                        Icons.event_available,
                        color: scheme.primary,
                      ),
                      title: Text(upcoming.first.title),
                      subtitle: Text(
                        '${nextSessionLabel(upcoming.first, now)} · ${upcoming.first.room}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(context, upcoming.first.id),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Liste')),
                    ButtonSegment(value: true, label: Text('Semaine')),
                  ],
                  selected: {_byWeek},
                  onSelectionChanged: (value) =>
                      setState(() => _byWeek = value.first),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final category in [null, ...clubCategories])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(category ?? 'Tous'),
                            selected: _category == category,
                            onSelected: (_) =>
                                setState(() => _category = category),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final level in [null, ...clubLevels])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(level ?? 'Tous niveaux'),
                            selected: _level == level,
                            onSelected: (_) => setState(() => _level = level),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (courses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 32),
                    child: Center(
                      child: Text('Aucun cours dans cette catégorie.'),
                    ),
                  )
                else if (_byWeek)
                  for (final entry in _weekGroups(courses, now).entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Text(
                        entry.key,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    for (final course in entry.value) ...[
                      _CourseCard(course: course, now: now),
                      const SizedBox(height: 8),
                    ],
                  ]
                else
                  for (final course in _sorted(courses, now)) ...[
                    _CourseCard(course: course, now: now),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
    );
  }

  void _open(BuildContext context, int courseId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CourseScreen(courseId: courseId)),
    );
  }
}

List<FitnessCourse> _sorted(List<FitnessCourse> courses, DateTime now) {
  return [...courses]..sort((a, b) {
    final left = nextSessionAt(a, now);
    final right = nextSessionAt(b, now);
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  });
}

Map<String, List<FitnessCourse>> _weekGroups(
  List<FitnessCourse> courses,
  DateTime now,
) {
  final groups = <String, List<FitnessCourse>>{};
  for (final course in _sorted(courses, now)) {
    final heading = nextSessionLabel(course, now).split(' · ').first;
    groups.putIfAbsent(heading, () => []).add(course);
  }
  return groups;
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.now});

  final FitnessCourse course;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final places = course.joined
        ? 'Inscrit'
        : course.isFull
        ? 'Complet'
        : '${course.spotsLeft} places';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                clubIcon(course.category),
                color: scheme.onPrimaryContainer,
              ),
            ),
            title: Text(
              course.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${course.coach} · ${course.level}\n${nextSessionLabel(course, now)} · ${course.room}',
            ),
            isThreeLine: true,
            trailing: Text(
              places,
              style: TextStyle(
                color: course.joined ? scheme.primary : scheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CourseScreen(courseId: course.id),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: course.fill, minHeight: 6),
            ),
          ),
        ],
      ),
    );
  }
}
