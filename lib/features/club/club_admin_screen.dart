import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../auth/sign_out_button.dart';
import 'club_provider.dart';
import 'models.dart';

class ClubAdminScreen extends StatelessWidget {
  const ClubAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final courses = context.watch<ClubProvider>().courses;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gérer les cours'),
        actions: const [SignOutButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CourseEditor()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Cours'),
      ),
      body: courses.isEmpty
          ? const Center(child: Text('Aucun cours pour le moment.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              itemCount: courses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final course = courses[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(course.title),
                    subtitle: Text(
                      '${course.category} · ${course.enrolled}/${course.capacity} inscrits'
                      '${course.active ? '' : ' · fermé'}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context, course),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourseEditor(course: course),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _delete(BuildContext context, FitnessCourse course) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce cours ?'),
        content: Text(course.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<ClubProvider>().deleteCourse(course.id);
    } on ClubException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class CourseEditor extends StatefulWidget {
  const CourseEditor({super.key, this.course});

  final FitnessCourse? course;

  @override
  State<CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends State<CourseEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _coach;
  late final TextEditingController _description;
  late final TextEditingController _weekday;
  late final TextEditingController _time;
  late final TextEditingController _duration;
  late final TextEditingController _capacity;
  late final TextEditingController _room;
  late String _category;
  late String _level;
  late bool _active;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final course = widget.course;
    _title = TextEditingController(text: course?.title ?? '');
    _coach = TextEditingController(text: course?.coach ?? '');
    _description = TextEditingController(text: course?.description ?? '');
    _weekday = TextEditingController(text: course?.weekday ?? '');
    _time = TextEditingController(text: course?.timeLabel ?? '');
    _duration = TextEditingController(text: '${course?.durationMin ?? 45}');
    _capacity = TextEditingController(text: '${course?.capacity ?? 12}');
    _room = TextEditingController(text: course?.room ?? 'Salle principale');
    _category = course?.category ?? clubCategories.first;
    _level = course?.level ?? clubLevels.first;
    _active = course?.active ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _coach.dispose();
    _description.dispose();
    _weekday.dispose();
    _time.dispose();
    _duration.dispose();
    _capacity.dispose();
    _room.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<ClubProvider>().saveCourse(
        id: widget.course?.id,
        title: _title.text,
        coach: _coach.text,
        description: _description.text,
        category: _category,
        weekday: _weekday.text,
        timeLabel: _time.text,
        durationMin: int.parse(_duration.text.trim()),
        capacity: int.parse(_capacity.text.trim()),
        level: _level,
        room: _room.text,
        active: _active,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } on ClubException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.course == null ? 'Nouveau cours' : 'Modifier le cours',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Nom du cours'),
              validator: (value) => (value == null || value.trim().length < 3)
                  ? 'Nom trop court.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _coach,
              decoration: const InputDecoration(labelText: 'Coach'),
              validator: (value) => (value == null || value.trim().length < 2)
                  ? 'Indiquez le coach.'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                for (final category in clubCategories)
                  DropdownMenuItem(value: category, child: Text(category)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _level,
              decoration: const InputDecoration(labelText: 'Niveau'),
              items: [
                for (final level in clubLevels)
                  DropdownMenuItem(value: level, child: Text(level)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _level = value);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _weekday,
              decoration: const InputDecoration(
                labelText: 'Jour',
                hintText: 'Lundi et mercredi',
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Indiquez le jour.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _time,
              decoration: const InputDecoration(
                labelText: 'Heure',
                hintText: '18:30',
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Indiquez l\'heure.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Durée (minutes)'),
              validator: (value) {
                final minutes = int.tryParse(value?.trim() ?? '');
                if (minutes == null) return 'Nombre invalide.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _capacity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Places'),
              validator: (value) {
                final places = int.tryParse(value?.trim() ?? '');
                if (places == null) return 'Nombre invalide.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _room,
              decoration: const InputDecoration(labelText: 'Salle'),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Indiquez la salle.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (value) => (value == null || value.trim().length < 10)
                  ? 'Décrivez le cours.'
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Inscriptions ouvertes'),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(
                widget.course == null ? 'Créer le cours' : 'Enregistrer',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
