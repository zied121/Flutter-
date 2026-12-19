import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart';
import 'club_provider.dart';
import 'models.dart';

class CourseScreen extends StatelessWidget {
  const CourseScreen({super.key, required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context) {
    final club = context.watch<ClubProvider>();
    final matches = club.courses.where((course) => course.id == courseId);
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cours')),
        body: const Center(child: Text('Ce cours n\'est plus disponible.')),
      );
    }
    final course = matches.first;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(course.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  clubIcon(course.category),
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  course.category,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (!course.active)
                const _Badge(label: 'Fermé')
              else if (course.isFull && !course.joined)
                const _Badge(label: 'Complet'),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            nextSessionLabel(course, DateTime.now()),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(course.schedule),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: course.fill, minHeight: 8),
          ),
          const SizedBox(height: 6),
          Text(
            '${course.enrolled} inscrits · ${_places(course.spotsLeft)} restante${course.spotsLeft == 1 ? '' : 's'}',
          ),
          const SizedBox(height: 16),
          Text(course.description),
          const SizedBox(height: 16),
          _Fact(icon: Icons.person_outline, text: 'Coach ${course.coach}'),
          _Fact(icon: Icons.meeting_room_outlined, text: course.room),
          _Fact(icon: Icons.speed, text: 'Niveau ${course.level}'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _action(context, course),
            child: Text(
              course.joined ? 'Se désinscrire' : 'Rejoindre le cours',
            ),
          ),
          if (context.watch<AuthProvider>().user?.isAdmin ?? false) ...[
            const SizedBox(height: 24),
            Text(
              'Inscrits',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _Roster(key: ValueKey(course.enrolled), courseId: course.id),
          ],
        ],
      ),
    );
  }

  VoidCallback? _action(BuildContext context, FitnessCourse course) {
    if (!course.joined && (!course.active || course.isFull)) return null;
    return () async {
      final club = context.read<ClubProvider>();
      try {
        if (course.joined) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Quitter ce cours ?'),
              content: Text(course.title),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Rester inscrit'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Se désinscrire'),
                ),
              ],
            ),
          );
          if (confirmed != true || !context.mounted) return;
          await club.leave(course.id);
        } else {
          final name = context.read<AuthProvider>().user?.name ?? '';
          await club.join(course.id, userName: name);
        }
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              course.joined
                  ? 'Inscription annulée.'
                  : 'Vous êtes inscrit à ${course.title}.',
            ),
          ),
        );
      } on ClubException catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    };
  }
}

class _Roster extends StatefulWidget {
  const _Roster({super.key, required this.courseId});

  final int courseId;

  @override
  State<_Roster> createState() => _RosterState();
}

class _RosterState extends State<_Roster> {
  late Future<List<ClubMember>> _members;

  @override
  void initState() {
    super.initState();
    _members = context.read<ClubProvider>().membersOf(widget.courseId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _members,
      builder: (context, snapshot) {
        final members = snapshot.data;
        if (members == null) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (members.isEmpty) {
          return const Text('Aucun inscrit pour le moment.');
        }
        return Column(
          children: [
            for (final member in members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(member.name),
              ),
          ],
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: scheme.onErrorContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

String _places(int count) => count <= 1 ? '$count place' : '$count places';

IconData clubIcon(String category) {
  return switch (category) {
    'Yoga' => Icons.self_improvement_outlined,
    'Renfo' => Icons.fitness_center_outlined,
    'HIIT' => Icons.bolt_outlined,
    _ => Icons.directions_run_outlined,
  };
}
