import 'package:flutter/material.dart';
import 'add_meal_page.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/Models/food_item_model.dart';

class NutritionPageContent extends StatefulWidget {
  const NutritionPageContent({super.key});

  @override
  State<NutritionPageContent> createState() => _NutritionPageContentState();
}

class _NutritionPageContentState extends State<NutritionPageContent> {
  double _waterMl = 0;
  double _todayCalories = 0;
  static const double _goalMl = 3000;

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
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF05070D), Color(0xFF0B0F1A), Color(0xFF121826)],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 30),
                  _buildStatsRow(),
                  const SizedBox(height: 32),
                  const Text(
                    "Workout Meals",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildMealsList(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          _buildWaterBar(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "NUTRITION SECTION",
          style: TextStyle(
            color: Colors.orange[400],
            fontSize: 12,
            letterSpacing: 4,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          text: const TextSpan(
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.2,
            ),
            children: [
              TextSpan(text: "Fuel Your\n"),
              TextSpan(
                text: "Workout",
                style: TextStyle(color: Colors.orange),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          "Discover healthy meals designed to boost your energy, improve recovery, and support your fitness goals.",
          style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  elevation: 10,
                  shadowColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  "Explore Plans",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _addMeal,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  foregroundColor: Colors.orange,
                  elevation: 0,
                  side: BorderSide(
                    color: Colors.orange.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.add, size: 20),
                label: const Text(
                  "Add Meal",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsRow() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                title: "Daily Calories",
                value: _todayCalories.toStringAsFixed(0),
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: _StatCard(title: "Protein Goal", value: "145g"),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: const [
            Expanded(
              child: _StatCard(title: "Fat Goal", value: "65g"),
            ),
            SizedBox(width: 16),
            Expanded(
              child: _StatCard(title: "Carbs Goal", value: "250g"),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMealsList() {
    return Column(
      children: meals
          .map(
            (meal) => Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: _MealCard(meal: meal),
            ),
          )
          .toList(),
    );
  }

  // ── Sticky water intake bar ──────────────────────────────────────────────────
  Widget _buildWaterBar(BuildContext context) {
    final progress = (_waterMl / _goalMl).clamp(0.0, 1.0);
    final reached = _waterMl >= _goalMl;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 20),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117),
        border: Border(
          top: BorderSide(color: Colors.blue.withValues(alpha: 0.18), width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.water_drop, color: Colors.blue, size: 20),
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
                    const Text(
                      "Water Intake",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      reached
                          ? "Goal reached! 🎉"
                          : "${_formatWater(_waterMl)} / ${_formatWater(_goalMl)}",
                      style: TextStyle(
                        color: reached ? Colors.green[400] : Colors.blue,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOut,
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.07),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        reached ? Colors.green : Colors.blue,
                      ),
                    ),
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
                color: Colors.blue,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    "Add",
                    style: TextStyle(
                      color: Colors.white,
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
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF0D1117),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            "How much did you drink?",
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "${widget.remaining.toInt()}ml remaining to reach your goal",
            style: const TextStyle(color: Colors.white38, fontSize: 12),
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
                    color: sel ? Colors.blue : const Color(0xFF1C2130),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: sel
                          ? Colors.blue
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                    boxShadow: sel
                        ? [
                            BoxShadow(
                              color: Colors.blue.withValues(alpha: 0.25),
                              blurRadius: 8,
                            ),
                          ]
                        : [],
                  ),
                  child: Text(
                    _labels[i],
                    style: TextStyle(
                      color: sel ? Colors.white : Colors.white60,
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
              const Text(
                "Custom",
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const Spacer(),
              Text(
                _custom >= 1000
                    ? "${(_custom / 1000).toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}L"
                    : "${_custom.toInt()}ml",
                style: const TextStyle(
                  color: Colors.blue,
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
              activeTrackColor: Colors.blue,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
              thumbColor: Colors.blue,
              overlayColor: Colors.blue.withValues(alpha: 0.12),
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
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                "Add ${_custom.toInt()}ml",
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── _StatCard ────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  const _StatCard({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1F2E), Color(0xFF111522)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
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
  const _MealCard({required this.meal});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1F2E), Color(0xFF111522)],
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.15),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withValues(alpha: 0.12),
            blurRadius: 24,
            spreadRadius: 2,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 220,
                width: double.infinity,
                child: Hero(
                  tag: meal.name,
                  child: Image.network(meal.image, fit: BoxFit.cover),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    meal.level,
                    style: TextStyle(
                      color: Colors.orange[400],
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        meal.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        "${meal.calories} kcal",
                        style: TextStyle(
                          color: Colors.orange[400],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _MacroBox(label: "PROTEIN", value: meal.protein),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MacroBox(label: "CARBS", value: meal.carbs),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MacroBox(label: "FATS", value: meal.fats),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      elevation: 10,
                      shadowColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      "Add To Meal Plan",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0D111B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
