import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/gemini_load.dart';
import 'activity_provider.dart';
import 'profile_insight.dart';
import 'profile_provider.dart';
import 'user_profile.dart';
import 'weight_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _age;
  late final TextEditingController _height;
  late Sex _sex;
  late ActivityLevel _activity;
  late Set<FoodPreference> _preferences;

  @override
  void initState() {
    super.initState();
    final p = context.read<ProfileProvider>().profile;
    _age = TextEditingController(text: p?.age.toString() ?? '');
    _height = TextEditingController(text: p?.heightCm.toString() ?? '');
    _sex = p?.sex ?? Sex.female;
    _activity = p?.activity ?? ActivityLevel.light;
    _preferences = {...?p?.preferences};
    _age.addListener(() => setState(() {}));
    _height.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    HapticFeedback.mediumImpact();
    await context.read<ProfileProvider>().save(_draft());
    if (mounted) Navigator.pop(context);
  }

  UserProfile _draft() => UserProfile(
    sex: _sex,
    age: int.parse(_age.text.trim()),
    heightCm: double.parse(_height.text.trim().replaceAll(',', '.')),
    activity: _activity,
    preferences: _preferences,
  );

  Future<void> _validateGoal(ProfileInsight insight) async {
    if (!_formKey.currentState!.validate()) return;
    final profile = context.read<ProfileProvider>();
    final weights = context.read<WeightProvider>();
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.mediumImpact();
    await profile.save(_draft());
    await weights.saveGoal(insight.goal);
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Objectif conseillé enregistré.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context)
        .textTheme
        .titleSmall
        ?.copyWith(fontWeight: FontWeight.bold);

    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Sexe (pour le calcul du métabolisme)', style: labelStyle),
            const SizedBox(height: 8),
            SegmentedButton<Sex>(
              segments: [
                for (final s in Sex.values)
                  ButtonSegment(
                    value: s,
                    label: Text(s.label),
                    icon: Icon(s == Sex.female
                        ? Icons.female_rounded
                        : Icons.male_rounded),
                  ),
              ],
              selected: {_sex},
              showSelectedIcon: false,
              onSelectionChanged: (s) {
                HapticFeedback.selectionClick();
                setState(() => _sex = s.first);
              },
            ),
            const SizedBox(height: 24),
            Text('Âge', style: labelStyle),
            const SizedBox(height: 8),
            TextFormField(
              controller: _age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: 'Ex. 25',
                suffixText: 'ans',
                prefixIcon: Icon(Icons.cake_outlined),
              ),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null) return 'Nombre invalide';
                if (n < 18) return 'Calcul réservé aux adultes (18 ans et +)';
                if (n > 100) return 'Âge invalide';
                return null;
              },
            ),
            const SizedBox(height: 24),
            Text('Taille', style: labelStyle),
            const SizedBox(height: 8),
            TextFormField(
              controller: _height,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                hintText: 'Ex. 175',
                suffixText: 'cm',
                prefixIcon: Icon(Icons.height_rounded),
              ),
              validator: (v) {
                final n =
                    double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                if (n == null) return 'Nombre invalide';
                if (n < 120 || n > 230) return 'Entre 120 et 230 cm';
                return null;
              },
            ),
            const SizedBox(height: 24),
            Text('Niveau d\'activité', style: labelStyle),
            const SizedBox(height: 8),
            DropdownButtonFormField<ActivityLevel>(
              initialValue: _activity,
              isExpanded: true,
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.directions_run_rounded)),
              items: [
                for (final a in ActivityLevel.values)
                  DropdownMenuItem(
                    value: a,
                    child: Text(a.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _activity = v);
              },
            ),
            const SizedBox(height: 24),
            Text('Préférences alimentaires', style: labelStyle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pref in FoodPreference.values)
                  FilterChip(
                    label: Text(pref.label),
                    selected: _preferences.contains(pref),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _preferences.add(pref);
                        } else {
                          _preferences.remove(pref);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _InsightCard(
              age: int.tryParse(_age.text.trim()),
              height: double.tryParse(_height.text.trim().replaceAll(',', '.')),
              sex: _sex,
              activity: _activity,
              preferences: _preferences,
              onValidate: _validateGoal,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.save_rounded),
              label: const Text('Enregistrer mon profil'),
              onPressed: _save,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final int? age;
  final double? height;
  final Sex sex;
  final ActivityLevel activity;
  final Set<FoodPreference> preferences;
  final ValueChanged<ProfileInsight> onValidate;

  const _InsightCard({
    required this.age,
    required this.height,
    required this.sex,
    required this.activity,
    required this.preferences,
    required this.onValidate,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weight = context.watch<WeightProvider>().latest?.weightKg;
    final logged = context.watch<ActivityProvider>().weekMinutes;
    final ready = age != null &&
        age! >= 18 &&
        height != null &&
        height! >= 120 &&
        height! <= 230;
    final draft = ready
        ? UserProfile(
            sex: sex,
            age: age!,
            heightCm: height!,
            activity: activity,
            preferences: preferences,
          )
        : null;

    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Profil détecté par OpenAI',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (draft == null || weight == null)
              Text(
                weight == null
                    ? 'Ajoutez une pesée pour calculer un objectif réaliste.'
                    : 'Complétez l\'âge et la taille pour classer le profil.',
                style: TextStyle(color: scheme.onPrimaryContainer),
              )
            else
              GeminiLoad<ProfileInsight>(
                token: '$age|$height|$sex|$activity|$preferences|$weight|$logged',
                load: () => ProfileInsight.analyze(
                  profile: draft,
                  weightKg: weight,
                  loggedMinutes: logged == 0 ? null : logged,
                ),
                loading: Text(
                  'OpenAI lit votre profil…',
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
                builder: (context, insight) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      insight.name,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Objectif conseillé  ${insight.paceLabel}',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${insight.kcal.round()} kcal par jour',
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      insight.explanation,
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => onValidate(insight),
                      child: const Text('Valider mon objectif'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
