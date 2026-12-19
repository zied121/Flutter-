import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/gemini_load.dart';
import 'weight_provider.dart';
import 'weight_screen.dart';
import 'activity_log.dart';
import 'activity_provider.dart';
import 'activity_suggester.dart';
import 'activity_type.dart';
import 'profile_insight.dart';
import 'profile_provider.dart';
import 'training_program.dart';
import '../auth/sign_out_button.dart';
import 'add_edit_activity_screen.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ActivityProvider>();
    final wp = context.watch<WeightProvider>();
    final weight = wp.latest?.weightKg ?? 70.0;

    final suggestionToken =
        '${wp.goal?.type}|${p.weekEquivalentMinutes}|${p.dayMinutes}|${p.strengthSessions}|$weight|${p.typesThisWeek}|${p.typesToday}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activité'),
        actions: const [SignOutButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'activity-fab',
        icon: const Icon(Icons.add),
        label: const Text('Activité'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddEditActivityScreen()),
        ),
      ),
      body: p.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                _DayPicker(day: p.selectedDay),
                if (wp.latest == null) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.scale_outlined),
                      title: const Text('Pesée manquante'),
                      subtitle: const Text(
                        'Les calories d\'activité utilisent 70 kg tant qu\'aucune pesée n\'est enregistrée.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const WeightScreen()),
                      ),
                    ),
                  ),
                ],
                _SummaryCard(provider: p),
                const _ProgramCard(),
                if (p.isToday && p.dayMinutes >= 90) ...[
                  const SizedBox(height: 12),
                  const _InfoBox(
                    'Belle journée active ! Pensez à vous reposer et à bien '
                    'vous hydrater : la récupération fait partie du progrès.',
                  ),
                ],
                if (p.isToday)
                  GeminiLoad<List<Suggestion>>(
                    token: suggestionToken,
                    load: () => ActivitySuggester.suggest(
                      goal: wp.goal?.type,
                      weekEqMinutes: p.weekEquivalentMinutes,
                      todayMinutes: p.dayMinutes,
                      doneThisWeek: p.typesThisWeek,
                      doneToday: p.typesToday,
                      strengthSessions: p.strengthSessions,
                      weightKg: weight,
                    ),
                    loading: const Padding(
                      padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
                      child: Text('OpenAI prépare les propositions du jour…'),
                    ),
                    builder: (context, suggestions) {
                      if (suggestions.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                            child: Text(
                              'Propositions pour aujourd\'hui',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          for (final s in suggestions)
                            _SuggestionTile(s: s, weightKg: weight),
                        ],
                      );
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                  child: Text(
                    'Activités du jour',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.dayItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Aucune activité enregistrée')),
                  )
                else
                  for (final a in p.dayItems) _ActivityTile(log: a),
                const SizedBox(height: 16),
                const _InfoBox(
                  'Estimations indicatives. En cas de maladie, de douleur ou '
                  'de reprise après une longue pause, demandez l\'avis d\'un '
                  'professionnel de santé.',
                ),
              ],
            ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard();

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>().profile;
    final weight = context.watch<WeightProvider>();
    final kg = weight.latest?.weightKg;
    if (profile == null || kg == null) return const SizedBox.shrink();
    final logged = context.watch<ActivityProvider>().weekMinutes;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GeminiLoad<TrainingProgram>(
        token: '${profile.age}|${profile.activity}|$kg|$logged|${weight.goal?.type}',
        load: () async {
          final insight = await ProfileInsight.analyze(
            profile: profile,
            weightKg: kg,
            loggedMinutes: logged == 0 ? null : logged,
          );
          if (insight == null) {
            throw Exception('Profil indisponible');
          }
          return TrainingProgram.analyze(
            profileName: insight.name,
            profileExplanation: insight.explanation,
            goal: weight.goal?.type ?? insight.suggestedType,
            weightKg: kg,
            weekMinutes: logged,
          );
        },
        loading: const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('OpenAI prépare le programme de la semaine…'),
          ),
        ),
        builder: (context, program) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Programme · semaine ${program.weekOfMonth}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${program.calories(kg)} kcal prévues · ${program.reason}',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                for (final session in program.sessions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(session.type.icon, color: scheme.primary),
                    title: Text(
                      '${session.weekdayLabel} · ${session.type.label} · ${session.minutes} min',
                    ),
                    subtitle: Text(
                      '≈ ${estimateKcal(type: session.type, intensity: session.intensity, minutes: session.minutes, weightKg: kg).round()} kcal',
                    ),
                    trailing: const Icon(Icons.add),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddEditActivityScreen(
                          preset: Suggestion(
                            session.type,
                            session.intensity,
                            session.minutes,
                            program.reason,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayPicker extends StatelessWidget {
  final DateTime day;
  const _DayPicker({required this.day});

  @override
  Widget build(BuildContext context) {
    final p = context.read<ActivityProvider>();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () =>
              p.changeDay(DateTime(day.year, day.month, day.day - 1)),
        ),
        TextButton(
          child: Text(DateFormat('EEEE d MMMM', 'fr').format(day)),
          onPressed: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: day,
              firstDate: DateTime(2020),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (d != null) p.changeDay(d);
          },
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () =>
              p.changeDay(DateTime(day.year, day.month, day.day + 1)),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final ActivityProvider provider;
  const _SummaryCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio =
        (provider.weekEquivalentMinutes / ActivityProvider.weeklyTarget).clamp(
          0.0,
          1.0,
        );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: scheme.onPrimary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Big('${provider.dayMinutes}', 'min aujourd\'hui'),
                _Big('${provider.dayKcal.round()}', 'kcal brûlées'),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Semaine : ${provider.weekMinutes} min '
              '(objectif ${ActivityProvider.weeklyTarget} min)',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: scheme.onPrimary.withValues(alpha: 0.25),
              color: scheme.onPrimary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Big extends StatelessWidget {
  final String value;
  final String label;
  const _Big(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onPrimary;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: c, fontWeight: FontWeight.bold),
          ),
          Text(label),
        ],
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  final Suggestion s;
  final double weightKg;
  const _SuggestionTile({required this.s, required this.weightKg});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kcal = estimateKcal(
      type: s.type,
      intensity: s.intensity,
      minutes: s.minutes,
      weightKg: weightKg,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(s.type.icon, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.type.label} · ${s.minutes} min · '
                      '${s.intensity.label}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '≈ ${kcal.round()} kcal',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.reason,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddEditActivityScreen(preset: s),
                  ),
                ),
                child: const Text('Ajouter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  final ActivityLog log;
  const _ActivityTile({required this.log});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.read<ActivityProvider>();
    final messenger = ScaffoldMessenger.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Dismissible(
          key: ValueKey(log.id),
          direction: DismissDirection.endToStart,
          background: Container(
            color: scheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
          ),
          onDismissed: (_) {
            p.delete(log.id);
            messenger.clearSnackBars();
            messenger.showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: const Text('Activité supprimée'),
                action: SnackBarAction(
                  label: 'Annuler',
                  onPressed: () => p.add(log),
                ),
              ),
            );
          },
          child: Material(
            color: scheme.surfaceContainerLow,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(log.type.icon, color: scheme.onPrimaryContainer),
              ),
              title: Text(log.type.label),
              subtitle: Text(
                [
                  '${log.durationMin} min',
                  log.intensity.label,
                  if (log.note != null) log.note!,
                ].join(' · '),
              ),
              trailing: Text(
                '${log.kcal.round()} kcal',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddEditActivityScreen(log: log),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String text;
  const _InfoBox(this.text);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
