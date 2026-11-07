import 'package:flutter/material.dart';
import 'add_meal_page.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/Models/food_item_model.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/data/nutrition_targets.dart';

class NutritionPageContent extends StatefulWidget {
  const NutritionPageContent({super.key});

  @override
  State<NutritionPageContent> createState() => _NutritionPageContentState();
}

class _NutritionPageContentState extends State<NutritionPageContent> {
  double _waterMl = 0;
  double _todayCalories = 0;
  static const double _goalMl = 3000;
  final _mealsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _todayCalories = DailyTrackingService.getTodayCalories();
  }

  Future<void> _addMeal() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const AddMealPage()),
    );
    if (!mounted || result == null) return;
    final food = result['food'];
    final servings = (result['servings'] as num?)?.toDouble() ?? 1.0;
    final days = (result['days'] as List?)?.whereType<DateTime>() ?? const [];
    for (final day in days.isEmpty ? [DateTime.now()] : days) {
      final total = await DailyTrackingService.addCalories(
        calories: (food is FoodItem ? food.calories : 0) * servings,
        date: day,
      );
      if (_sameDate(day, DateTime.now())) _todayCalories = total;
    }
    if (mounted) setState(() {});
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _addWater(double ml) {
    setState(() => _waterMl = (_waterMl + ml).clamp(0, _goalMl));
  }

  String _formatWater(double ml) {
    if (ml >= 1000) return '${(ml / 1000).toStringAsFixed(1)}L';
    return '${ml.toInt()}ml';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                _buildHeader(context),
                const SizedBox(height: 20),
                const _SectionLabel('Daily Targets'),
                const SizedBox(height: 10),
                _buildStatsRow(),
                const SizedBox(height: 20),
                _SectionLabel('Workout Meals', key: _mealsKey),
                const SizedBox(height: 10),
                _buildMealsList(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        _buildWaterBar(context),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nutrition',
          style: TextStyle(
            color: c.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w300,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
              letterSpacing: 0.5,
              height: 1.2,
            ),
            children: [
              const TextSpan(text: 'Fuel Your '),
              TextSpan(
                text: 'Workout',
                style: TextStyle(color: c.accent),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Healthy meals to boost your energy, improve recovery, and support your goals.',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w300,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _scrollToMeals,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Explore Plans'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _addMeal,
                style: OutlinedButton.styleFrom(
                  backgroundColor: c.accentSoft,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add Meal'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsRow() {
    // Goals follow the profile (bodyweight, goal, training days).
    return ListenableBuilder(
      listenable: UserProvider.instance,
      builder: (context, _) {
        final t = macroTargetsFor(UserProvider.instance.userProfile);
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.local_fire_department_outlined,
                    title: 'Daily Calories',
                    value: _todayCalories.toStringAsFixed(0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.egg_outlined,
                    title: 'Protein Goal',
                    value: '${t.protein}g',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.opacity,
                    title: 'Fat Goal',
                    value: '${t.fat}g',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.grain,
                    title: 'Carbs Goal',
                    value: '${t.carbs}g',
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// Logs a suggested meal's calories for today.
  Future<void> _logMeal(Meal meal) async {
    final total = await DailyTrackingService.addCalories(
      calories: meal.calories.toDouble(),
    );
    if (!mounted) return;
    setState(() => _todayCalories = total);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          '${meal.name} added to today: +${meal.calories} kcal '
          '(${total.toStringAsFixed(0)} kcal so far)',
        ),
      ),
    );
  }

  void _scrollToMeals() {
    final target = _mealsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildMealsList() {
    return Column(
      children: meals
          .map(
            (meal) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _MealCard(meal: meal, onAdd: () => _logMeal(meal)),
            ),
          )
          .toList(),
    );
  }

  // ── Sticky water intake bar ──────────────────────────────────────────────────
  Widget _buildWaterBar(BuildContext context) {
    final c = context.colors;
    final progress = (_waterMl / _goalMl).clamp(0.0, 1.0);
    final reached = _waterMl >= _goalMl;
    final barColor = reached ? Colors.greenAccent : c.accent;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 20),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.water_drop, color: c.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Water Intake',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      reached
                          ? 'Goal reached! 🎉'
                          : '${_formatWater(_waterMl)} / ${_formatWater(_goalMl)}',
                      style: TextStyle(
                        color: barColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: c.border,
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => _openWaterSheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, color: Colors.black, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'Add',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openWaterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _WaterAddSheet(
        onAdd: (ml) => _addWater(ml),
        remaining: (_goalMl - _waterMl).clamp(0, _goalMl),
      ),
    );
  }
}

// ─── Section label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: context.colors.textMuted,
        letterSpacing: 1.8,
      ),
    );
  }
}

// ─── Water quick-add sheet ────────────────────────────────────────────────────

class _WaterAddSheet extends StatefulWidget {
  final ValueChanged<double> onAdd;
  final double remaining;
  const _WaterAddSheet({required this.onAdd, required this.remaining});

  @override
  State<_WaterAddSheet> createState() => _WaterAddSheetState();
}

class _WaterAddSheetState extends State<_WaterAddSheet> {
  static const _presets = [150.0, 250.0, 330.0, 500.0, 750.0, 1000.0];
  static const _labels = ['150ml', '250ml', '330ml', '500ml', '750ml', '1L'];

  double _custom = 250;
  double? _selected = 250;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'How much did you drink?',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.remaining.toInt()}ml remaining to reach your goal',
            style: TextStyle(color: c.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 20),

          // Quick preset grid
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(_presets.length, (i) {
              final sel = _selected == _presets[i];
              return GestureDetector(
                onTap: () => setState(() {
                  _selected = _presets[i];
                  _custom = _presets[i];
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: sel ? c.accentSoft : c.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? c.accent : c.border),
                  ),
                  child: Text(
                    _labels[i],
                    style: TextStyle(
                      color: sel ? c.accent : c.textSecondary,
                      fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }),
          ),

          const SizedBox(height: 24),

          // Custom slider
          Row(
            children: [
              Text(
                'Custom',
                style: TextStyle(color: c.textSecondary, fontSize: 13),
              ),
              const Spacer(),
              Text(
                _custom >= 1000
                    ? "${(_custom / 1000).toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}L"
                    : '${_custom.toInt()}ml',
                style: TextStyle(
                  color: c.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
              activeTrackColor: c.accent,
              inactiveTrackColor: c.border,
              thumbColor: c.accent,
              overlayColor: c.accent.withValues(alpha: 0.12),
            ),
            child: Slider(
              value: _custom,
              min: 50,
              max: 1000,
              divisions: 19,
              onChanged: (v) => setState(() {
                _custom = v;
                _selected = _presets.contains(v) ? v : null;
              }),
            ),
          ),

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                widget.onAdd(_custom);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text('Add ${_custom.toInt()}ml'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── _StatCard ────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: c.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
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

// ─── Meal data ────────────────────────────────────────────────────────────────

class Meal {
  final String name;
  final int calories;
  final String protein;
  final String carbs;
  final String fats;
  final String level;
  final String image;

  const Meal({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.level,
    required this.image,
  });
}

const List<Meal> meals = [
  Meal(
    name: "Mass Gainer Bowl",
    calories: 720,
    protein: "52g",
    carbs: "68g",
    fats: "18g",
    level: "Bulking",
    image:
        "https://images.unsplash.com/photo-1512621776951-a57141f2eefd?q=80&w=1200&auto=format&fit=crop",
  ),
  Meal(
    name: "Shredded Chicken",
    calories: 430,
    protein: "46g",
    carbs: "15g",
    fats: "10g",
    level: "Cutting",
    image:
        "https://images.unsplash.com/photo-1546793665-c74683f339c1?q=80&w=1200&auto=format&fit=crop",
  ),
  Meal(
    name: "Power Oats",
    calories: 510,
    protein: "30g",
    carbs: "58g",
    fats: "12g",
    level: "Energy",
    image:
        "https://images.unsplash.com/photo-1517673400267-0251440c45dc?q=80&w=1200&auto=format&fit=crop",
  ),
];

// ─── _MealCard ────────────────────────────────────────────────────────────────

class _MealCard extends StatelessWidget {
  final Meal meal;
  final VoidCallback onAdd;
  const _MealCard({required this.meal, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 180,
                width: double.infinity,
                child: Hero(
                  tag: meal.name,
                  child: Image.network(
                    meal.image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: c.surfaceRaised,
                      child: Icon(
                        Icons.restaurant,
                        color: c.textMuted,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    meal.level,
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        meal.name,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${meal.calories} kcal',
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MacroBox(label: 'PROTEIN', value: meal.protein),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroBox(label: 'CARBS', value: meal.carbs),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MacroBox(label: 'FATS', value: meal.fats),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: onAdd,
                    child: const Text('Add To Meal Plan'),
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

// ─── _MacroBox ────────────────────────────────────────────────────────────────

class _MacroBox extends StatelessWidget {
  final String label;
  final String value;
  const _MacroBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: c.textMuted,
              fontSize: 10,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
