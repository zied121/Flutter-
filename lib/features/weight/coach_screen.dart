import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../../core/gemini_load.dart';
import 'activity_provider.dart';
import 'coach_service.dart';
import 'goal.dart';
import 'health_service.dart';
import 'milestone_planner.dart';
import 'nutrition_calculation.dart';
import 'profile_insight.dart';
import 'profile_provider.dart';
import 'weekly_review.dart';
import 'weight_forecast.dart';
import 'weight_provider.dart';
import '../../core/app_session.dart';
import '../auth/sign_out_button.dart';
import '../meals/data/database_helper.dart';

class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final _service = CoachService();
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _loading = false;
  int _mealDays = 0;
  int _weekMealKcal = 0;

  @override
  void initState() {
    super.initState();
    _messages.add(
      ChatMessage(isUser: false, text: 'Je prépare votre bilan du jour.'),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _greet();
      _loadWeekMeals();
    });
  }

  Future<void> _greet() async {
    final facts = await _facts();
    if (!mounted) return;
    if (_messages.length != 1 || _messages.first.isUser) return;
    String text;
    try {
      text = await _service.greet(facts);
    } catch (_) {
      text = coachGreeting(facts);
    }
    if (!mounted) return;
    if (_messages.length != 1 || _messages.first.isUser) return;
    setState(() {
      _messages[0] = ChatMessage(isUser: false, text: text);
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadWeekMeals() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    var days = 0;
    var kcal = 0;
    for (var i = 0; i < 7; i++) {
      final day = start.add(Duration(days: i));
      if (day.isAfter(now)) break;
      try {
        final meals = await DatabaseHelper.instance.getMealsByDate(
          DateFormat('yyyy-MM-dd').format(day),
          signedInUserId,
        );
        if (meals.isNotEmpty) days++;
        kcal += meals.fold<int>(0, (sum, meal) => sum + meal.totalCalories);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _mealDays = days;
      _weekMealKcal = kcal;
    });
  }

  Future<CoachFacts> _facts() async {
    final wp = context.read<WeightProvider>();
    final profile = context.read<ProfileProvider>().profile;
    final activity = context.read<ActivityProvider>();
    final goal = wp.goal;
    final targets = resolveNutritionTargets(
      profile: profile,
      weightKg: wp.latest?.weightKg,
      goal: goal,
    );
    var kcalToday = 0;
    var proteinToday = 0.0;
    var mealCount = 0;
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final meals = await DatabaseHelper.instance.getMealsByDate(
        today,
        signedInUserId,
      );
      mealCount = meals.length;
      for (final meal in meals) {
        kcalToday += meal.totalCalories;
        proteinToday += meal.items.fold<double>(
          0,
          (sum, item) => sum + item.protein,
        );
      }
    } catch (_) {}
    final plan = goal == null ? null : MilestonePlanner.build(goal, wp.entries);
    ProfileInsight? insight;
    WeightForecast? forecast;
    try {
      insight = profile == null
          ? null
          : await ProfileInsight.analyze(
              profile: profile,
              weightKg: wp.latest?.weightKg,
              loggedMinutes: activity.weekMinutes == 0
                  ? null
                  : activity.weekMinutes,
            );
      forecast = await WeightForecast.analyze(wp.entries, goal: goal);
    } catch (_) {}
    return CoachFacts(
      weightKg: wp.latest?.weightKg,
      goalLabel: goal?.type.label,
      targetKg: goal?.targetWeightKg,
      planLabel: switch (plan?.status) {
        PlanStatus.ahead => 'en avance',
        PlanStatus.onTrack => 'dans les temps',
        PlanStatus.behind => 'en retard',
        null => null,
      },
      kcalTarget: targets?.kcal.round(),
      proteinTargetG: targets?.proteinG,
      kcalToday: kcalToday,
      proteinTodayG: proteinToday,
      mealCount: mealCount,
      activityMinutes: activity.todayMinutes,
      profileName: insight?.name,
      forecastLine: forecast?.headline,
    );
  }

  Future<String> _buildSummary(CoachFacts facts) async {
    final wp = context.read<WeightProvider>();
    final profile = context.read<ProfileProvider>().profile;
    final goal = wp.goal;

    final b = StringBuffer();

    if (goal != null) {
      b.writeln(
        'Objectif : ${goal.type.label}, de '
        '${goal.startWeightKg.toStringAsFixed(1)} kg à '
        '${goal.targetWeightKg.toStringAsFixed(1)} kg avant le '
        '${goal.targetDate.toIso8601String().substring(0, 10)}.',
      );
    } else {
      b.writeln('Objectif : Pas encore d\'objectif défini.');
    }

    if (wp.latest != null) {
      b.writeln('Poids actuel : ${wp.latest!.weightKg.toStringAsFixed(1)} kg.');
    } else {
      b.writeln('Poids actuel : Aucune pesée enregistrée.');
    }
    if (facts.profileName != null) {
      b.writeln('Profil détecté : ${facts.profileName}.');
    }
    if (facts.forecastLine != null) {
      b.writeln('Prévision : ${facts.forecastLine}');
    }

    final cutoff = DateTime.now().subtract(const Duration(days: 14));
    final recent = wp.entries.where((e) => e.date.isAfter(cutoff)).toList();
    if (recent.isNotEmpty) {
      b.writeln('Pesées des 14 derniers jours :');
      for (final e in recent) {
        b.writeln(
          '- ${e.date.toIso8601String().substring(0, 10)} : '
          '${e.weightKg.toStringAsFixed(1)} kg',
        );
      }
    }

    if (goal != null) {
      final plan = MilestonePlanner.build(goal, wp.entries);
      if (plan != null) {
        b.writeln(
          'Statut du plan : ${switch (plan.status) {
            PlanStatus.ahead => 'en avance',
            PlanStatus.onTrack => 'dans les temps',
            PlanStatus.behind => 'en retard',
          }}, écart de '
          '${plan.deviationKg.toStringAsFixed(1)} kg par rapport au poids '
          'attendu (${plan.expectedNowKg.toStringAsFixed(1)} kg). '
          'Rythme prévu : ${plan.weeklyRateKg.toStringAsFixed(2)} kg/semaine.',
        );
      }
    }

    final targets = resolveNutritionTargets(
      profile: profile,
      weightKg: wp.latest?.weightKg,
      goal: goal,
    );
    if (targets != null) {
      b.writeln(
        'Objectif calorique : ${targets.kcal.round()} kcal/jour '
        '(protéines ${targets.proteinG.round()} g, glucides ${targets.carbsG.round()} g, '
        'lipides ${targets.fatG.round()} g).',
      );
    }

    if (HealthService.isSupported) {
      try {
        final steps = await HealthService().stepsToday();
        if (steps != null) b.writeln('Pas aujourd\'hui : $steps.');
      } catch (_) {}
    }

    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final meals = await DatabaseHelper.instance.getMealsByDate(
        today,
        signedInUserId,
      );
      final kcal = meals.fold<int>(0, (sum, meal) => sum + meal.totalCalories);
      final protein = meals.fold<double>(
        0,
        (sum, meal) =>
            sum + meal.items.fold<double>(0, (s, item) => s + item.protein),
      );
      b.writeln(
        'Journal alimentaire du jour : ${meals.length} repas, $kcal kcal, '
        '${protein.round()} g de protéines.',
      );
    } catch (_) {}

    b.writeln('Activité notée aujourd\'hui : ${facts.activityMinutes} min.');
    if (facts.kcalLeft != null) {
      b.writeln('Calories restantes aujourd\'hui : ${facts.kcalLeft} kcal.');
    }

    return b.toString();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _textController.text).trim();
    if (text.isEmpty || _loading) return;

    if (presetText == null) {
      _textController.clear();
    }

    setState(() {
      _messages.add(ChatMessage(isUser: true, text: text));
      _loading = true;
    });
    _scrollToBottom();

    try {
      final facts = await _facts();
      final summary = await _buildSummary(facts);
      final history = _messages.skip(1).take(_messages.length - 2).toList();

      final result = await _service.chat(
        contextSummary: summary,
        facts: facts,
        history: history,
        userMessage: text,
      );

      if (mounted) {
        setState(() {
          _messages.add(
            ChatMessage(
              isUser: false,
              text: result.responseText,
              retrievedSources: result.sources.isEmpty ? null : result.sources,
            ),
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            ChatMessage(
              isUser: false,
              text: 'Désolé, une erreur est survenue : ${e.toString()}',
            ),
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        _scrollToBottom();
      }
    }
  }

  void _resetChat() {
    setState(() {
      _messages
        ..clear()
        ..add(
          ChatMessage(isUser: false, text: 'Je prépare votre bilan du jour.'),
        );
    });
    _greet();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, size: 22),
            SizedBox(width: 8),
            Text('Coach NutriLens'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Réinitialiser la discussion',
            icon: const Icon(Icons.refresh),
            onPressed: _resetChat,
          ),
          const SignOutButton(),
        ],
      ),
      body: Column(
        children: [
          // Banner d'avertissement bienveillant
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Conseils donnés par l\'IA à titre indicatif, ne remplaçant pas un avis médical.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),

          _WeekPanel(mealDays: _mealDays, mealKcal: _weekMealKcal),
          // Liste des messages du chatbot
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _loading) {
                  return const _LoadingBubble();
                }
                final msg = _messages[index];
                return _ChatBubble(message: msg);
              },
            ),
          ),

          // Suggestions d'actions rapides
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                _ActionChip(
                  label: 'Jour',
                  onTap: () => context.read<AppNav>().open(AppSection.today),
                ),
                _ActionChip(
                  label: 'Journal',
                  onTap: () => context.read<AppNav>().open(AppSection.journal),
                ),
                _ActionChip(
                  label: 'Suivi',
                  onTap: () => context.read<AppNav>().open(AppSection.progress),
                ),
                _ActionChip(
                  label: 'Boutique',
                  onTap: () => context.read<AppNav>().open(AppSection.shop),
                ),
                _ActionChip(
                  label: 'Où j\'en suis ?',
                  onTap: () => _sendMessage('Où j\'en suis aujourd\'hui ?'),
                ),
                _ActionChip(
                  label: 'Repas de ce soir',
                  onTap: () => _sendMessage('Que manger ce soir ?'),
                ),
                _ActionChip(
                  label: 'Plan 7 jours',
                  onTap: () => _sendMessage(
                    'Donne-moi un plan pour les 7 prochains jours.',
                  ),
                ),
                _ActionChip(
                  label: 'Après un écart',
                  onTap: () =>
                      _sendMessage('J\'ai fait un écart, comment reprendre ?'),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Barre d'envoi de message
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Posez une question à votre coach...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    onPressed: _loading ? null : () => _sendMessage(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekPanel extends StatelessWidget {
  final int mealDays;
  final int mealKcal;

  const _WeekPanel({required this.mealDays, required this.mealKcal});

  @override
  Widget build(BuildContext context) {
    final weights = context.watch<WeightProvider>();
    final activity = context.watch<ActivityProvider>();
    final profile = context.watch<ProfileProvider>().profile;
    final scheme = Theme.of(context).colorScheme;
    final token =
        '${activity.weekEquivalentMinutes}|${activity.weekKcal}|$mealDays|$mealKcal|${profile?.age}|${weights.goal?.targetWeightKg}|${weights.latest?.weightKg}|${weights.entries.length}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GeminiLoad<WeeklyReview>(
        token: token,
        load: () async {
          ProfileInsight? insight;
          WeightForecast? forecast;
          try {
            insight = profile == null
                ? null
                : await ProfileInsight.analyze(
                    profile: profile,
                    weightKg: weights.latest?.weightKg,
                    loggedMinutes: activity.weekMinutes == 0
                        ? null
                        : activity.weekMinutes,
                  );
            forecast = await WeightForecast.analyze(
              weights.entries,
              goal: weights.goal,
            );
          } catch (_) {}
          return WeeklyReview.analyze(
            weekMinutes: activity.weekEquivalentMinutes,
            weekActivityKcal: activity.weekKcal,
            mealDays: mealDays,
            mealKcal: mealKcal,
            hasProfile: profile != null,
            hasGoal: weights.goal != null,
            hasWeighIn: weights.latest != null,
            insight: insight,
            forecast: forecast,
          );
        },
        loading: const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Text('OpenAI rédige le bilan de la semaine…'),
          ),
        ),
        builder: (context, review) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bilan de la semaine',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(review.body),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final badge in review.badges)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          badge.earned
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          size: 16,
                          color: badge.earned ? scheme.primary : scheme.outline,
                        ),
                        label: Text(badge.label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;

  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final timeStr = DateFormat('HH:mm').format(message.timestamp);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                Icons.auto_awesome,
                size: 16,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? scheme.primary : scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FormattedText(
                    message.text,
                    style: TextStyle(
                      color: isUser ? scheme.onPrimary : scheme.onSurface,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 10,
                        color: isUser
                            ? scheme.onPrimary.withValues(alpha: 0.7)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _LoadingBubble extends StatelessWidget {
  const _LoadingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              Icons.auto_awesome,
              size: 16,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Le coach réfléchit...',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ActionChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ActionChip(
        label: Text(label),
        onPressed: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class _FormattedText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _FormattedText(this.text, {required this.style});

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((line) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 2.0),
          child: _buildLine(line),
        );
      }).toList(),
    );
  }

  Widget _buildLine(String line) {
    final spans = <TextSpan>[];
    final parts = line.split('**');

    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(
        TextSpan(
          text: parts[i],
          style: i % 2 == 1
              ? style.copyWith(fontWeight: FontWeight.bold)
              : style,
        ),
      );
    }

    return Text.rich(TextSpan(children: spans));
  }
}
