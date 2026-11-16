import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../auth/sign_out_button.dart';
import 'activity_provider.dart';
import 'activity_screen.dart';
import 'goal.dart';
import 'goal_screen.dart';
import 'nutrition_calculation.dart';
import 'nutrition_screen.dart';
import 'profile_provider.dart';
import 'weight_provider.dart';
import 'weight_screen.dart';

class ProgressHub extends StatelessWidget {
  const ProgressHub({super.key});

  @override
  Widget build(BuildContext context) {
    final weight = context.watch<WeightProvider>();
    final activity = context.watch<ActivityProvider>();
    final profile = context.watch<ProfileProvider>().profile;
    final latest = weight.latest?.weightKg;
    final goal = weight.goal;
    final targets = resolveNutritionTargets(
      profile: profile,
      weightKg: latest,
      goal: goal,
    );
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Suivi'),
        actions: const [SignOutButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Poids, objectif, calories et activité au même endroit.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          _HubCard(
            icon: Icons.scale_outlined,
            title: 'Poids',
            subtitle: latest == null
                ? 'Aucune pesée pour le moment'
                : '${latest.toStringAsFixed(1)} kg',
            action: latest == null ? 'Ajouter une pesée' : 'Voir l\'historique',
            onTap: () => _open(context, const WeightScreen()),
          ),
          _HubCard(
            icon: Icons.flag_outlined,
            title: 'Objectif',
            subtitle: goal == null
                ? 'Pas encore de poids cible'
                : '${goal.type.label} · ${goal.targetWeightKg.toStringAsFixed(1)} kg',
            action: goal == null ? 'Définir un objectif' : 'Modifier le plan',
            onTap: () => _open(context, const GoalScreen()),
          ),
          _HubCard(
            icon: Icons.local_fire_department_outlined,
            title: 'Calories',
            subtitle: targets == null
                ? 'Profil, pesée ou objectif manquant'
                : '${targets.kcal.round()} kcal par jour',
            action: 'Voir les objectifs',
            onTap: () => _open(context, const NutritionScreen()),
          ),
          _HubCard(
            icon: Icons.directions_run_outlined,
            title: 'Activité',
            subtitle: activity.loading
                ? 'Chargement…'
                : '${activity.dayMinutes} min aujourd\'hui · ${activity.weekEquivalentMinutes} min cette semaine',
            action: 'Ouvrir l\'activité',
            onTap: () => _open(context, const ActivityScreen()),
          ),
          _HubCard(
            icon: Icons.restaurant_outlined,
            title: 'Journal',
            subtitle: 'Revenir aux repas du jour',
            action: 'Ouvrir le journal',
            onTap: () => context.read<AppNav>().open(AppSection.journal),
          ),
          _HubCard(
            icon: Icons.storefront_outlined,
            title: 'Boutique',
            subtitle: 'Whey, créatine, vitamines et t-shirts',
            action: 'Voir la boutique',
            onTap: () => context.read<AppNav>().open(AppSection.shop),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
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
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      action,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
