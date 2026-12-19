import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'club_provider.dart';
import 'course_screen.dart';
import 'models.dart';

class MyCoursesScreen extends StatelessWidget {
  const MyCoursesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final joined = [...context.watch<ClubProvider>().joined]
      ..sort((a, b) {
        final left = nextSessionAt(a, now);
        final right = nextSessionAt(b, now);
        if (left == null) return 1;
        if (right == null) return -1;
        return left.compareTo(right);
      });
    return Scaffold(
      appBar: AppBar(title: const Text('Mes cours')),
      body: joined.isEmpty
          ? const Center(child: Text('Vous n\'êtes inscrit à aucun cours.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: joined.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final course = joined[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(clubIcon(course.category)),
                    title: Text(course.title),
                    subtitle: Text(
                      '${nextSessionLabel(course, now)}\n${course.room}',
                    ),
                    isThreeLine: true,
                    trailing: course.active
                        ? const Icon(Icons.chevron_right)
                        : const Text('Fermé'),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourseScreen(courseId: course.id),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
