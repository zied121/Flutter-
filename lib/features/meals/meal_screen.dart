import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../../core/app_session.dart';
import '../../core/gemini_load.dart';
import '../weight/nutrition_calculation.dart';
import '../weight/profile_provider.dart';
import '../weight/weight_provider.dart';
import 'meal_photo.dart';
import 'data/database_helper.dart';
import 'data/meal_analyzer.dart';
import 'meal_suggestions.dart';
import 'food_dialog.dart';
import 'food_search_screen.dart';
import 'meal_helpers.dart';
import 'models/detected_food.dart';
import 'models/food_item.dart';
import 'models/meal.dart';
import 'models/meal_with_items.dart';
import '../auth/sign_out_button.dart';
import 'recipes_screen.dart';

enum SortOption {
  recent('Récents'),
  oldest('Anciens'),
  kcalDesc('Plus caloriques'),
  kcalAsc('Moins caloriques'),
  type('Type de repas');

  final String label;
  const SortOption(this.label);
}

class MealScreen extends StatefulWidget {
  const MealScreen({super.key});

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  final _db = DatabaseHelper.instance;
  int get _userId => signedInUserId;

  DateTime _date = DateTime.now();
  List<MealWithItems> _meals = [];
  bool _loading = false;
  String _query = '';
  SortOption _sort = SortOption.recent;

  String get _dateIso => DateFormat('yyyy-MM-dd').format(_date);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await _db.getMealsByDate(_dateIso, _userId);
    if (!mounted) return;
    setState(() => _meals = m);
  }

  void _changeDay(int offset) {
    setState(
      () => _date = DateTime(_date.year, _date.month, _date.day + offset),
    );
    _load();
  }

  void _goToday() {
    setState(() => _date = DateTime.now());
    _load();
  }

  /// Repas filtrés par la recherche et triés.
  List<MealWithItems> get _shown {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<MealWithItems>.from(_meals)
        : _meals
              .where(
                (mw) =>
                    mw.meal.type.toLowerCase().contains(q) ||
                    mw.items.any((i) => i.name.toLowerCase().contains(q)),
              )
              .toList();
    switch (_sort) {
      case SortOption.recent:
        filtered.sort((a, b) => b.meal.id!.compareTo(a.meal.id!));
      case SortOption.oldest:
        filtered.sort((a, b) => a.meal.id!.compareTo(b.meal.id!));
      case SortOption.kcalDesc:
        filtered.sort((a, b) => b.totalCalories.compareTo(a.totalCalories));
      case SortOption.kcalAsc:
        filtered.sort((a, b) => a.totalCalories.compareTo(b.totalCalories));
      case SortOption.type:
        filtered.sort(
          (a, b) => mealTypes
              .indexOf(a.meal.type)
              .compareTo(mealTypes.indexOf(b.meal.type)),
        );
    }
    return filtered;
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ----- Actions repas -----
  Future<void> _addManualMeal(String type) async {
    await _db.insertMeal(Meal(userId: _userId, date: _dateIso, type: type));
    await _load();
  }

  Future<String> _savePhoto(Uint8List bytes) => saveMealPhoto(bytes);

  Future<void> _analyzeAndSave(
    String type,
    Future<List<DetectedFood>> Function() analyze, {
    Uint8List? photo,
  }) async {
    setState(() => _loading = true);
    try {
      final foods = await analyze();
      final path = photo != null ? await _savePhoto(photo) : null;
      final mealId = await _db.insertMeal(
        Meal(userId: _userId, date: _dateIso, type: type, photoPath: path),
      );
      for (final f in foods) {
        await _db.insertFood(
          FoodItem(
            mealId: mealId,
            name: f.name,
            quantityG: f.quantityG,
            calories: f.calories,
            protein: f.protein,
            carbs: f.carbs,
            fat: f.fat,
          ),
        );
      }
      await _load();
    } catch (e) {
      if (photo != null) {
        try {
          final path = await _savePhoto(photo);
          await _db.insertMeal(
            Meal(userId: _userId, date: _dateIso, type: type, photoPath: path),
          );
          await _load();
          _showError(
            'Photo enregistrée. L\'analyse est saturée pour le moment : ajoutez les aliments avec +.',
          );
          return;
        } catch (_) {}
      }
      _showError(errMsg(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickPhoto(String type, ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      await _analyzeAndSave(
        type,
        () => MealAnalyzer.analyzePhoto(bytes),
        photo: bytes,
      );
    } catch (e) {
      _showError('Impossible de récupérer la photo');
    }
  }

  Future<void> _describeMeal(String type) async {
    final mealCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();

    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Décris ton repas'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: mealCtrl,
                onChanged: (_) => setS(() {}),
                decoration: const InputDecoration(
                  labelText: 'Repas / Aliments',
                  hintText: 'Ex : Escalope, riz, yaourt...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setS(() {}),
                decoration: const InputDecoration(
                  labelText: 'Quantité (g)',
                  hintText: 'Ex : 200',
                  suffixText: 'g',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: mealCtrl.text.trim().isEmpty
                  ? null
                  : () {
                      final meal = mealCtrl.text.trim();
                      final qty = qtyCtrl.text.trim();
                      final combined = qty.isNotEmpty
                          ? '$qty g de $meal'
                          : meal;
                      Navigator.pop(ctx, combined);
                    },
              child: const Text('Analyser'),
            ),
          ],
        ),
      ),
    );

    if (text != null) {
      await _analyzeAndSave(type, () => MealAnalyzer.analyzeText(text));
    }
  }

  Future<bool> _confirm(String title, String text) async {
    final cs = Theme.of(context).colorScheme;
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Supprimer', style: TextStyle(color: cs.error)),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _deleteMeal(MealWithItems mw) async {
    final ok = await _confirm(
      'Supprimer ce repas ?',
      'Le repas « ${mw.meal.type} » et ses ${mw.items.length} aliment(s) seront supprimés. Cette action est définitive.',
    );
    if (!ok) return;
    await _db.deleteMeal(mw.meal.id!);
    await deleteMealPhoto(mw.meal.photoPath);
    await _load();
  }

  // ----- Actions aliments -----
  Future<void> _openFoodDialog(int mealId, FoodItem? item) async {
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => FoodDialog(mealId: mealId, item: item),
    );
    if (result is FoodItem) {
      if (result.id == null) {
        await _db.insertFood(result);
      } else {
        await _db.updateFood(result);
      }
    } else if (result == 'delete' && item != null) {
      final ok = await _confirm(
        'Supprimer cet aliment ?',
        '« ${item.name} » sera retiré de ce repas.',
      );
      if (ok) await _db.deleteFood(item.id!);
    }
    await _load();
  }

  // ----- Navigation -----
  Future<void> _openSearch() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const FoodSearchScreen()),
  );

  Future<void> _openRecipes() async {
    final res = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(builder: (_) => const RecipesScreen()),
    );
    if (res != null) {
      await _analyzeAndSave(
        res['type']!,
        () => MealAnalyzer.analyzeText(res['description']!),
      );
    }
  }

  // ----- Feuille d'ajout -----

  Future<void> _addSuggested(SuggestedMeal suggestion) async {
    final mealId = await _db.insertMeal(
      Meal(userId: _userId, date: _dateIso, type: suggestion.mealType),
    );
    for (final food in suggestion.foods) {
      await _db.insertFood(
        FoodItem(
          mealId: mealId,
          name: food.name,
          quantityG: food.quantityG,
          calories: food.calories,
          protein: food.protein,
          carbs: food.carbs,
          fat: food.fat,
        ),
      );
    }
    await _load();
  }

  void _openAddSheet() {
    var type = defaultType();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ajouter un repas',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: mealTypes
                        .map(
                          (t) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(t),
                              selected: t == type,
                              onSelected: (_) => setS(() => type = t),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 16),
                _ActionRow(
                  Icons.photo_camera_outlined,
                  'Prendre une photo',
                  "L'IA estime les calories de ton assiette",
                  () {
                    Navigator.pop(ctx);
                    _pickPhoto(type, ImageSource.camera);
                  },
                ),
                const SizedBox(height: 10),
                _ActionRow(
                  Icons.photo_library_outlined,
                  'Importer une photo',
                  'Choisis une image de ta galerie',
                  () {
                    Navigator.pop(ctx);
                    _pickPhoto(type, ImageSource.gallery);
                  },
                ),
                const SizedBox(height: 10),
                _ActionRow(
                  Icons.edit_outlined,
                  'Décrire mon repas',
                  'Ex : 2 œufs, du pain et un café',
                  () {
                    Navigator.pop(ctx);
                    _describeMeal(type);
                  },
                ),
                const SizedBox(height: 10),
                _ActionRow(
                  Icons.playlist_add,
                  'Ajout manuel',
                  'Crée le repas et saisis les aliments',
                  () {
                    Navigator.pop(ctx);
                    _addManualMeal(type);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ----- UI -----
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shown = _shown;
    final weights = context.watch<WeightProvider>();
    final targets = resolveNutritionTargets(
      profile: context.watch<ProfileProvider>().profile,
      weightKg: weights.latest?.weightKg,
      goal: weights.goal,
    );
    final proteinToday = _meals
        .expand((meal) => meal.items)
        .fold<double>(0, (sum, item) => sum + item.protein);
    final lowProtein =
        targets != null &&
        targets.proteinG > 0 &&
        _meals.isNotEmpty &&
        proteinToday < targets.proteinG * 0.6;

    final children = <Widget>[
      _DateBar(
        date: _date,
        onPrev: () => _changeDay(-1),
        onNext: () => _changeDay(1),
        onToday: _goToday,
      ),
      _SummaryCard(
        meals: _meals,
        kcalGoal: targets?.kcal.round() ?? goalKcal,
        proteinGoal: targets?.proteinG ?? goalProtein,
        carbsGoal: targets?.carbsG ?? goalCarbs,
        fatGoal: targets?.fatG ?? goalFat,
        personalized: targets != null,
      ),
      if (targets != null)
        GeminiLoad<SuggestedMeal>(
          token:
              '${defaultType()}|${targets.kcal.round()}|${_meals.fold<int>(0, (sum, meal) => sum + meal.totalCalories)}|${context.watch<ProfileProvider>().profile?.preferences}|$_dateIso',
          load: () {
            final eaten = _meals.fold<int>(
              0,
              (sum, meal) => sum + meal.totalCalories,
            );
            final profile = context.read<ProfileProvider>().profile;
            return MealSuggestions.suggest(
              mealType: defaultType(),
              remainingKcal: targets.kcal.round() - eaten,
              preferences: profile?.preferences ?? const {},
              eatenToday: [
                for (final meal in _meals)
                  for (final item in meal.items) item.name,
              ],
            );
          },
          loading: const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('OpenAI prépare un repas adapté…'),
            ),
          ),
          builder: (context, suggestion) => _SuggestionCard(
            meal: suggestion,
            onAdd: () => _addSuggested(suggestion),
          ),
        ),
      if (targets == null)
        EntryCard(
          icon: Icons.insights_outlined,
          title: 'Personnaliser mes objectifs',
          subtitle: 'Profil, pesée et plan de poids pour un total calculé',
          onTap: () => context.read<AppNav>().open(AppSection.progress),
        ),
      if (lowProtein)
        EntryCard(
          icon: Icons.fitness_center,
          title: 'Protéines en retard',
          subtitle: 'La boutique a du whey et d\'autres compléments',
          onTap: () => context.read<AppNav>().open(
            AppSection.shop,
            shopCategory: 'Whey',
          ),
        ),
      EntryCard(
        icon: Icons.search,
        title: "Calories d'un aliment",
        subtitle: 'Cherche riz, pain, yaourt… et découvre ses valeurs',
        onTap: _openSearch,
      ),
      EntryCard(
        icon: Icons.restaurant_menu,
        title: 'Idées de repas',
        subtitle: 'Découvre des recettes et ajoute-les à ton journal',
        onTap: _openRecipes,
      ),
      if (_meals.isNotEmpty) _buildSearchSortBar(cs),
      if (_loading)
        Card(
          color: cs.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Analyse du repas…',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  color: cs.secondary,
                  borderRadius: BorderRadius.circular(20),
                ),
              ],
            ),
          ),
        ),
      if (_meals.isEmpty && !_loading)
        _EmptyState(onAdd: _openAddSheet)
      else if (shown.isEmpty && _meals.isNotEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Aucun résultat pour « $_query »',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        )
      else
        ...shown.map(
          (mw) => _MealCard(
            key: ValueKey(mw.meal.id),
            mw: mw,
            onDeleteMeal: () => _deleteMeal(mw),
            onAddFood: () => _openFoodDialog(mw.meal.id!, null),
            onEditFood: (f) => _openFoodDialog(mw.meal.id!, f),
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Repas'),
        actions: const [SignOutButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'meal-fab',
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Repas',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }

  Widget _buildSearchSortBar(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            hintText: 'Rechercher un aliment ou un repas',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text('Trier :  ', style: TextStyle(color: cs.onSurfaceVariant)),
              ...SortOption.values.map(
                (o) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(o.label),
                    selected: o == _sort,
                    onSelected: (_) => setState(() => _sort = o),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------- Composants ----------

class _DateBar extends StatelessWidget {
  final DateTime date;
  final VoidCallback onPrev, onNext, onToday;
  const _DateBar({
    required this.date,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    return Row(
      children: [
        IconButton(
          onPressed: onPrev,
          icon: Icon(Icons.chevron_left, color: cs.primary),
        ),
        Expanded(
          child: InkWell(
            onTap: onToday,
            child: Column(
              children: [
                Text(
                  prettyDate(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  isToday ? "Aujourd'hui" : "Revenir à aujourd'hui",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          onPressed: onNext,
          icon: Icon(Icons.chevron_right, color: cs.primary),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final List<MealWithItems> meals;
  final int kcalGoal;
  final double proteinGoal;
  final double carbsGoal;
  final double fatGoal;
  final bool personalized;

  const _SummaryCard({
    required this.meals,
    required this.kcalGoal,
    required this.proteinGoal,
    required this.carbsGoal,
    required this.fatGoal,
    required this.personalized,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = meals.expand((m) => m.items).toList();
    final kcal = items.fold<int>(0, (s, i) => s + i.calories);
    final protein = items.fold<double>(0, (s, i) => s + i.protein);
    final carbs = items.fold<double>(0, (s, i) => s + i.carbs);
    final fat = items.fold<double>(0, (s, i) => s + i.fat);
    final remaining = kcalGoal - kcal;
    final progress = kcalGoal <= 0 ? 0.0 : (kcal / kcalGoal).clamp(0.0, 1.0);

    final on = cs.onPrimary;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, Color.lerp(cs.primary, cs.secondary, 0.7)!],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 104,
                      height: 104,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 11,
                        color: on,
                        backgroundColor: on.withValues(alpha: 0.18),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$kcal',
                          style: TextStyle(
                            color: on,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'kcal',
                          style: TextStyle(
                            color: on.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total du jour',
                      style: TextStyle(
                        color: on,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      personalized
                          ? 'Objectif personnalisé : $kcalGoal kcal'
                          : 'Objectif par défaut : $kcalGoal kcal',
                      style: TextStyle(color: on.withValues(alpha: 0.8)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      remaining >= 0
                          ? 'Il te reste $remaining kcal'
                          : 'Dépassé de ${-remaining} kcal',
                      style: TextStyle(
                        color: remaining >= 0 ? on : cs.secondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!personalized) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Complétez le profil, une pesée et le plan pour un objectif calculé.',
                        style: TextStyle(
                          color: on.withValues(alpha: 0.75),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _MacroBar(
            'Protéines',
            protein,
            proteinGoal,
            const Color(0xFFEF4444),
            on,
          ),
          const SizedBox(height: 10),
          _MacroBar('Glucides', carbs, carbsGoal, const Color(0xFFF59E0B), on),
          const SizedBox(height: 10),
          _MacroBar('Lipides', fat, fatGoal, const Color(0xFF3B82F6), on),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double value, goal;
  final Color color;
  final Color on;
  const _MacroBar(this.label, this.value, this.goal, this.color, this.on);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: on, fontSize: 13)),
            Text(
              '${fmt(value)} / ${goal.toInt()} g',
              style: TextStyle(color: on.withValues(alpha: 0.8), fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: goal <= 0 ? 0 : (value / goal).clamp(0.0, 1.0),
            minHeight: 8,
            color: color,
            backgroundColor: on.withValues(alpha: 0.18),
          ),
        ),
      ],
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final SuggestedMeal meal;
  final VoidCallback onAdd;

  const _SuggestionCard({required this.meal, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Repas suggéré',
              style: TextStyle(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              meal.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(meal.reason),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onAdd,
              child: const Text('Ajouter ce repas'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealCard extends StatelessWidget {
  final MealWithItems mw;
  final VoidCallback onDeleteMeal, onAddFood;
  final ValueChanged<FoodItem> onEditFood;
  const _MealCard({
    super.key,
    required this.mw,
    required this.onDeleteMeal,
    required this.onAddFood,
    required this.onEditFood,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final photo = mw.meal.photoPath;
    final hasPhoto = photo != null && mealPhotoExists(photo);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    mealEmoji(mw.meal.type),
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mw.meal.type,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${mw.items.length} aliment${mw.items.length > 1 ? "s" : ""}',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${mw.totalCalories} kcal',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: cs.primary,
                    fontSize: 17,
                  ),
                ),
                IconButton(
                  onPressed: onDeleteMeal,
                  icon: Icon(Icons.delete_outline, color: cs.error),
                ),
              ],
            ),
            if (hasPhoto) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: mealPhotoView(photo),
              ),
            ],
            if (mw.items.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (var i = 0; i < mw.items.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: cs.surfaceContainerHighest),
                _FoodRow(
                  item: mw.items[i],
                  onTap: () => onEditFood(mw.items[i]),
                ),
              ],
            ],
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: onAddFood,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un aliment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodRow extends StatelessWidget {
  final FoodItem item;
  final VoidCallback onTap;
  const _FoodRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Text(foodEmoji(item.name), style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cap(item.name),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    '${fmt(item.quantityG)} g  •  P ${fmt(item.protein)}  G ${fmt(item.carbs)}  L ${fmt(item.fat)}',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Text(
              '${item.calories} kcal',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _ActionRow(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cs.primaryContainer,
          child: Icon(icon, color: cs.onPrimaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        onTap: onTap,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 12),
      child: Column(
        children: [
          Icon(Icons.restaurant_outlined, size: 64, color: cs.primary),
          const SizedBox(height: 12),
          const Text(
            'Aucun repas ce jour',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            "Prends ton assiette en photo ou décris ton repas : l'app calcule les calories pour toi.",
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: onAdd,
            child: const Text('Ajouter mon premier repas'),
          ),
        ],
      ),
    );
  }
}
