import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../../core/app_session.dart';
import '../../core/gemini_load.dart';
import '../auth/auth_provider.dart';
import '../auth/sign_out_button.dart';
import '../meals/data/database_helper.dart';
import '../meals/meal_helpers.dart';
import '../meals/models/meal_with_items.dart';
import '../weight/activity_provider.dart';
import '../weight/activity_screen.dart';
import '../weight/goal.dart';
import '../weight/nutrition_calculation.dart';
import '../weight/plan_screen.dart';
import '../weight/profile_insight.dart';
import '../weight/profile_provider.dart';
import '../weight/user_profile.dart';
import '../weight/weight_provider.dart';
import '../weight/weight_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  List<MealWithItems> _meals = [];
  bool _loadingMeals = true;
  bool _onScreen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final here = context.watch<AppNav>().index == AppSection.today;
    if (here && !_onScreen) {
      _onScreen = true;
      _loadMeals();
    } else if (!here) {
      _onScreen = false;
    }
  }

  Future<void> _loadMeals() async {
    if (AppSession.userId == null) return;
    final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final meals = await DatabaseHelper.instance.getMealsByDate(
      date,
      signedInUserId,
    );
    if (!mounted) return;
    setState(() {
      _meals = meals;
      _loadingMeals = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthProvider>().user?.name.trim();
    final firstName = (name == null || name.isEmpty)
        ? null
        : name.split(' ').first;
    final weights = context.watch<WeightProvider>();
    final activity = context.watch<ActivityProvider>();
    final targets = resolveNutritionTargets(
      profile: context.watch<ProfileProvider>().profile,
      weightKg: weights.latest?.weightKg,
      goal: weights.goal,
    );
    final items = _meals.expand((meal) => meal.items);
    final kcal = items.fold<int>(0, (sum, item) => sum + item.calories);
    final protein = _meals
        .expand((meal) => meal.items)
        .fold<double>(0, (sum, item) => sum + item.protein);
    final kcalGoal = targets?.kcal.round() ?? goalKcal;
    final proteinGoal = targets?.proteinG ?? goalProtein;
    final remaining = kcalGoal - kcal;
    final lowProtein =
        _meals.isNotEmpty && proteinGoal > 0 && protein < proteinGoal * 0.6;
    final latest = weights.latest;
    final goalLabel = weights.goal?.type.label;
    final weightLine = latest == null
        ? 'Aucune pesée enregistrée'
        : goalLabel == null
        ? '${latest.weightKg.toStringAsFixed(1)} kg'
        : '${latest.weightKg.toStringAsFixed(1)} kg · $goalLabel';
    final scheme = Theme.of(context).colorScheme;
    final hour = DateTime.now().hour;
    final hello = hour < 18 ? 'Bonjour' : 'Bonsoir';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aujourd\'hui'),
        actions: const [SignOutButton()],
      ),
      body: _loadingMeals
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text(
                  firstName == null ? hello : '$hello, $firstName',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('EEEE d MMMM', 'fr').format(DateTime.now()),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                _ProfileLine(
                  profile: context.watch<ProfileProvider>().profile,
                  weightKg: latest?.weightKg,
                  loggedMinutes: activity.weekMinutes,
                ),
                _CalorieCard(
                  eaten: kcal,
                  goal: kcalGoal,
                  remaining: remaining,
                  personalized: targets != null,
                  onOpenJournal: () =>
                      context.read<AppNav>().open(AppSection.journal),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        icon: Icons.fitness_center,
                        label: 'Protéines',
                        value: '${protein.round()} g',
                        detail: 'sur ${proteinGoal.round()} g',
                        progress: proteinGoal <= 0
                            ? 0
                            : (protein / proteinGoal).clamp(0.0, 1.0),
                        onTap: () =>
                            context.read<AppNav>().open(AppSection.journal),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        icon: Icons.directions_run,
                        label: 'Activité',
                        value: '${activity.todayMinutes} min',
                        detail: activity.todayMinutes == 0
                            ? 'Rien pour le moment'
                            : 'Aujourd\'hui',
                        progress: (activity.todayMinutes / 30).clamp(0.0, 1.0),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActivityScreen(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _LinkCard(
                  icon: Icons.scale_outlined,
                  title: 'Poids',
                  subtitle: weightLine,
                  action: latest == null
                      ? 'Ajouter une pesée'
                      : 'Voir le suivi',
                  onTap: () {
                    if (latest == null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const WeightScreen()),
                      );
                    } else {
                      context.read<AppNav>().open(AppSection.progress);
                    }
                  },
                ),
                if (targets == null) ...[
                  const SizedBox(height: 12),
                  _LinkCard(
                    icon: Icons.insights_outlined,
                    title: 'Objectif encore général',
                    subtitle: 'Le total du jour utilise $goalKcal kcal.',
                    action: 'Personnaliser dans Suivi',
                    onTap: () =>
                        context.read<AppNav>().open(AppSection.progress),
                  ),
                ],
                if (lowProtein) ...[
                  const SizedBox(height: 12),
                  _LinkCard(
                    icon: Icons.storefront_outlined,
                    title: 'Protéines en retard',
                    subtitle:
                        'Le whey de la boutique peut compléter la journée.',
                    action: 'Voir le whey',
                    onTap: () => context.read<AppNav>().open(
                      AppSection.shop,
                      shopCategory: 'Whey',
                    ),
                  ),
                ],
                if (_meals.isEmpty) ...[
                  const SizedBox(height: 12),
                  _LinkCard(
                    icon: Icons.restaurant_outlined,
                    title: 'Journal vide',
                    subtitle:
                        'Ajoutez le premier repas pour suivre les calories.',
                    action: 'Ouvrir le journal',
                    onTap: () =>
                        context.read<AppNav>().open(AppSection.journal),
                  ),
                ],
              ],
            ),
    );
  }
}

class _ProfileLine extends StatelessWidget {
  final UserProfile? profile;
  final double? weightKg;
  final int loggedMinutes;

  const _ProfileLine({
    required this.profile,
    required this.weightKg,
    required this.loggedMinutes,
  });

  @override
  Widget build(BuildContext context) {
    if (profile == null || weightKg == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GeminiLoad<ProfileInsight>(
        token: '${profile!.age}|${profile!.heightCm}|${profile!.activity}|$weightKg|$loggedMinutes',
        load: () => ProfileInsight.analyze(
          profile: profile!,
          weightKg: weightKg,
          loggedMinutes: loggedMinutes == 0 ? null : loggedMinutes,
        ),
        loading: Material(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: const ListTile(
            leading: Icon(Icons.auto_awesome),
            title: Text('OpenAI lit votre profil…'),
          ),
        ),
        builder: (context, insight) => Material(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            leading: Icon(Icons.auto_awesome, color: scheme.onPrimaryContainer),
            title: Text('Profil ${insight.name}'),
            subtitle: Text(
              '${insight.paceLabel} · ${insight.kcal.round()} kcal',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalorieCard extends StatelessWidget {
  const _CalorieCard({
    required this.eaten,
    required this.goal,
    required this.remaining,
    required this.personalized,
    required this.onOpenJournal,
  });

  final int eaten;
  final int goal;
  final int remaining;
  final bool personalized;
  final VoidCallback onOpenJournal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = scheme.onPrimary;
    final progress = goal <= 0 ? 0.0 : (eaten / goal).clamp(0.0, 1.0);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenJournal,
        borderRadius: BorderRadius.circular(28),
        child: Ink(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.primary,
                Color.lerp(scheme.primary, scheme.secondary, 0.7)!,
              ],
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 9,
                        color: on,
                        backgroundColor: on.withValues(alpha: 0.18),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Text(
                      '$eaten',
                      style: TextStyle(
                        color: on,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calories',
                      style: TextStyle(
                        color: on,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      remaining >= 0
                          ? '$remaining kcal restantes'
                          : 'Dépassé de ${-remaining} kcal',
                      style: TextStyle(color: on, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      personalized
                          ? 'Objectif $goal kcal'
                          : 'Objectif par défaut $goal kcal',
                      style: TextStyle(color: on.withValues(alpha: 0.8)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: on),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.progress,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(value: progress, minHeight: 6),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(icon, color: scheme.onPrimaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('$subtitle\n$action'),
        isThreeLine: true,
        trailing: Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
