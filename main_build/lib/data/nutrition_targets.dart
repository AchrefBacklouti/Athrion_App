import 'package:main_build/Models/user_profile.dart';

/// Daily protein, fat and carb targets in grams.
class MacroTargets {
  final int protein;
  final int fat;
  final int carbs;

  /// False when the profile had no bodyweight and the defaults were used.
  final bool personalised;

  const MacroTargets({
    required this.protein,
    required this.fat,
    required this.carbs,
    this.personalised = true,
  });

  int get calories => protein * 4 + carbs * 4 + fat * 9;

  /// Shown before the profile has a bodyweight.
  static const fallback = MacroTargets(
    protein: 145,
    fat: 65,
    carbs: 250,
    personalised: false,
  );
}

/// Grams per kg of bodyweight, from common sports-nutrition guidance
/// (protein 1.6–2.2 g/kg, fat ≈ 0.8–1 g/kg, carbs scaled with how much
/// you train):
///
/// - protein 2.0 g/kg, or 2.2 when losing fat or recomposing, to keep
///   muscle in a deficit;
/// - fat 0.9 g/kg, or 0.8 when losing fat;
/// - carbs 3 / 4 / 5 g/kg for ≤ 3, 4–5 and 6+ training days a week,
///   +0.5 when building muscle, −1 when losing fat.
///
/// [goal] is the onboarding text, possibly several goals joined by commas
/// ("Build strength, Build more muscle"). Results are rounded to 5 g.
MacroTargets macroTargets({
  required double? weightKg,
  String? goal,
  int? trainingDays,
}) {
  if (weightKg == null || weightKg < 30 || weightKg > 300) {
    return MacroTargets.fallback;
  }
  final g = (goal ?? '').toLowerCase();
  final losingFat = g.contains('lose fat') || g.contains('fat loss');
  final recomp = g.contains('recomp');
  final buildingMuscle = g.contains('muscle') && !losingFat;

  final days = trainingDays ?? 3;
  var carbsPerKg = days <= 3
      ? 3.0
      : days <= 5
      ? 4.0
      : 5.0;
  if (buildingMuscle) carbsPerKg += 0.5;
  if (losingFat) carbsPerKg -= 1;

  int round5(double grams) => (grams / 5).round() * 5;
  return MacroTargets(
    protein: round5(weightKg * (losingFat || recomp ? 2.2 : 2.0)),
    fat: round5(weightKg * (losingFat ? 0.8 : 0.9)),
    carbs: round5(weightKg * carbsPerKg),
  );
}

/// [macroTargets] for a stored profile (converts lbs to kg).
MacroTargets macroTargetsFor(UserProfile? profile) {
  final w = profile?.weight;
  return macroTargets(
    weightKg: w == null
        ? null
        : profile?.weightUnit == 'lbs'
        ? w / 2.2046
        : w,
    goal: profile?.goal,
    trainingDays: profile?.trainingDaysPerWeek,
  );
}
