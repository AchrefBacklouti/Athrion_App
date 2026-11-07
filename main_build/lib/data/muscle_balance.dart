import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/daily_tracking_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Muscle balance
//
// Each muscle's strength is compared with the user's OWN median muscle, not
// with other people. So a weak chest next to an equally weak back is still
// "balanced" (green); only muscles that stand out from the rest get colour.
//
// 1. Best estimated 1RM per exercise over the last 8 weeks (the same
//    estimator the rest of the app uses — see DailyTrackingService).
// 2. Strength index = e1RM ÷ a typical intermediate standard for that
//    exercise. Bodyweight is left out: it scales every index equally, so it
//    cancels when muscles are compared with each other.
// 3. Each exercise counts fully for its main muscles, half for secondary.
// 4. deviation = muscle index ÷ median index − 1.
// ─────────────────────────────────────────────────────────────────────────────

/// Colours of the Balance legend gradient.
const Color kBalanceLagging = Color(0xFF81D4FA);
const Color kBalanceBalanced = Color(0xFF68F868);
const Color kBalanceAhead = Color(0xFFE53935);
const Color kBalanceNoData = Color(0xFF8A8F98);

/// Within ±10% of the median is solid green; full blue/red at ±30%.
const double kBalancedBand = 0.10;
const double kFullColourAt = 0.30;

/// Fewer scored muscles than this and a median means little.
const int kMinScoredMuscles = 3;
const int kBalanceWindowDays = 56; // 8 weeks

/// Drawn muscles that are never scored: core work is mostly bodyweight, and
/// when a compound lift lists them as secondary, its load says nothing
/// about core strength. Shown grey, but not as "no data yet".
const Set<MuscleGroup> kUnscoredMuscles = {
  MuscleGroup.abs,
  MuscleGroup.obliques,
};

/// Fill colour for a muscle's deviation (null = no data → grey).
Color balanceColor(double? deviation) {
  if (deviation == null) return kBalanceNoData;
  final magnitude = deviation.abs();
  if (magnitude <= kBalancedBand) return kBalanceBalanced;
  final t = ((magnitude - kBalancedBand) / (kFullColourAt - kBalancedBand))
      .clamp(0.0, 1.0);
  return Color.lerp(
    kBalanceBalanced,
    deviation < 0 ? kBalanceLagging : kBalanceAhead,
    t,
  )!;
}

// ─── Strength standards ──────────────────────────────────────────────────────

/// e1RM of a typical intermediate male lifter, as a multiple of bodyweight.
/// Dumbbell values are per dumbbell. PLACEHOLDER VALUES — tune them.
class StrengthStandard {
  final double multiple;

  /// Lower-body lift (affects the sex adjustment).
  final bool lower;
  const StrengthStandard(this.multiple, {this.lower = false});
}

// Checked in order: dumbbell-specific and more specific names first.
// Bodyweight moves (pull-ups, dips, push-ups) and core work are left out:
// the logged kg is added weight or 0, which says little about strength.
const List<(List<String>, StrengthStandard)> _dumbbellStandards = [
  (['bench', 'chest press', 'incline'], StrengthStandard(0.38)),
  (['shoulder press', 'overhead press', 'arnold'], StrengthStandard(0.28)),
  (['row'], StrengthStandard(0.42)),
  (['hammer curl'], StrengthStandard(0.22)),
  (['curl'], StrengthStandard(0.20)),
  (['fly', 'flye'], StrengthStandard(0.16)),
  (['lateral raise', 'side raise'], StrengthStandard(0.12)),
  (['front raise'], StrengthStandard(0.12)),
  (['rear delt', 'reverse fly'], StrengthStandard(0.08)),
  (['kickback'], StrengthStandard(0.10)),
  (['skull crusher', 'skullcrusher', 'tricep'], StrengthStandard(0.18)),
  (['shrug'], StrengthStandard(0.60)),
  (['romanian', 'rdl', 'stiff leg'], StrengthStandard(0.50, lower: true)),
  (
    ['split squat', 'lunge', 'step up', 'step-up'],
    StrengthStandard(0.35, lower: true),
  ),
  (['goblet'], StrengthStandard(0.55, lower: true)),
];

const List<(List<String>, StrengthStandard)> _standards = [
  (
    ['romanian deadlift', 'rdl', 'stiff leg'],
    StrengthStandard(1.25, lower: true),
  ),
  (['hip thrust', 'glute bridge'], StrengthStandard(1.60, lower: true)),
  (['deadlift'], StrengthStandard(1.75, lower: true)),
  (['front squat'], StrengthStandard(1.15, lower: true)),
  (['hack squat'], StrengthStandard(1.60, lower: true)),
  (
    ['split squat', 'lunge', 'step up', 'step-up'],
    StrengthStandard(0.80, lower: true),
  ),
  (['leg press'], StrengthStandard(2.60, lower: true)),
  (['squat'], StrengthStandard(1.45, lower: true)),
  (['leg extension'], StrengthStandard(0.90, lower: true)),
  (['leg curl', 'hamstring curl'], StrengthStandard(0.70, lower: true)),
  (['calf'], StrengthStandard(1.40, lower: true)),
  (['adduct'], StrengthStandard(0.90, lower: true)),
  (['abduct'], StrengthStandard(0.90, lower: true)),
  (['close grip bench', 'close-grip bench'], StrengthStandard(0.95)),
  (['incline bench', 'incline press'], StrengthStandard(0.90)),
  (['decline bench', 'decline press'], StrengthStandard(1.15)),
  (['bench press', 'chest press'], StrengthStandard(1.10)),
  (['pec deck', 'machine fly'], StrengthStandard(0.75)),
  (['fly', 'flye', 'crossover'], StrengthStandard(0.30)),
  (
    ['overhead press', 'military press', 'shoulder press', 'push press'],
    StrengthStandard(0.70),
  ),
  (['lateral raise', 'side raise'], StrengthStandard(0.12)),
  (['face pull'], StrengthStandard(0.35)),
  (['rear delt', 'reverse fly'], StrengthStandard(0.15)),
  (['upright row'], StrengthStandard(0.50)),
  (['pulldown', 'pull down', 'pull-down'], StrengthStandard(0.85)),
  (['seated row', 'cable row'], StrengthStandard(0.85)),
  (['row'], StrengthStandard(0.95)),
  (['shrug'], StrengthStandard(1.40)),
  (['skull crusher', 'skullcrusher', 'french press'], StrengthStandard(0.45)),
  (['kickback'], StrengthStandard(0.10)),
  (['pushdown', 'push down', 'tricep'], StrengthStandard(0.45)),
  (['wrist curl'], StrengthStandard(0.30)),
  (['preacher'], StrengthStandard(0.40)),
  (['hammer curl'], StrengthStandard(0.45)),
  (['curl'], StrengthStandard(0.50)),
];

/// Women are relatively stronger in the lower body than the male standards
/// assume. A single factor for everything would cancel out (balance is
/// relative), so only the upper/lower ratio matters here.
const double _femaleUpper = 0.55;
const double _femaleLower = 0.70;

StrengthStandard? standardFor(String exerciseName) {
  final n =
      ' ${exerciseName.toLowerCase().replaceAll(RegExp(r'[^a-z]+'), ' ')} ';
  bool has(String k) => n.contains(' ${k.replaceAll('-', ' ')}');
  final dumbbell = has('dumbbell') || has('db');
  for (final (keywords, standard) in [
    if (dumbbell) ..._dumbbellStandards,
    ..._standards,
  ]) {
    if (keywords.any(has)) return standard;
  }
  return null;
}

// ─── Result ──────────────────────────────────────────────────────────────────

class MuscleBalance {
  /// Strength index per scored muscle (relative units).
  final Map<MuscleGroup, double> index;

  /// index ÷ median − 1 per scored muscle; empty without enough data.
  final Map<MuscleGroup, double> deviation;

  const MuscleBalance({required this.index, required this.deviation});

  static const empty = MuscleBalance(index: {}, deviation: {});

  bool get hasEnoughData => deviation.isNotEmpty;

  /// Drawn, scorable muscles with nothing to score yet.
  List<MuscleGroup> get noData => [
    for (final m in MuscleGroup.values)
      if (m.svgIds.isNotEmpty &&
          !kUnscoredMuscles.contains(m) &&
          !index.containsKey(m))
        m,
  ];

  /// 0–100: each muscle scores 100 inside the balanced band, falling to 0
  /// at 50% off the median; the score is the average. Null without data.
  int? get score {
    if (deviation.isEmpty) return null;
    final per = deviation.values.map((d) {
      final off = (d.abs() - kBalancedBand).clamp(0.0, 0.5 - kBalancedBand);
      return 100 * (1 - off / (0.5 - kBalancedBand));
    });
    return (per.reduce((a, b) => a + b) / deviation.length).round();
  }

  String get scoreLabel => switch (score) {
    null => 'Not enough data',
    >= 85 => 'Great balance',
    >= 70 => 'Good balance',
    >= 50 => 'Some imbalances',
    _ => 'Unbalanced',
  };
}

/// The user's balance from the last 8 weeks of workouts.
MuscleBalance currentMuscleBalance() => computeMuscleBalance(
  DailyTrackingService.getWorkoutDays(days: kBalanceWindowDays),
  female: UserProvider.instance.userProfile?.gender == 'female',
);

/// [days] as returned by `DailyTrackingService.getWorkoutDays`.
MuscleBalance computeMuscleBalance(
  List<Map<String, dynamic>> days, {
  bool female = false,
}) {
  // Best e1RM per exercise, plus the muscles it works.
  final best = <String, double>{};
  final muscles = <String, ExerciseMuscles>{};

  void consider(String name, double e1rm, ExerciseMuscles worked) {
    final key = name.trim().toLowerCase();
    if (e1rm <= 0 || worked.isEmpty) return;
    if (e1rm > (best[key] ?? 0)) {
      best[key] = e1rm;
      muscles[key] = worked;
    }
  }

  for (final day in days) {
    final sessions = (day['sessions'] as List?) ?? const [];
    for (final s in sessions) {
      if (s is! Map) continue;
      for (final ex in (s['exercises'] as List?) ?? const []) {
        if (ex is! Map) continue;
        final e1rm = (ex['e1rm'] as num?)?.toDouble();
        final name = ex['name']?.toString() ?? '';
        if (e1rm == null || name.isEmpty) continue;
        final primary = _muscleSet(ex['primary']);
        consider(
          name,
          e1rm,
          primary.isEmpty
              ? ExerciseMuscleResolver.fromName(name)
              : ExerciseMuscles(primary, _muscleSet(ex['secondary'])),
        );
      }
    }
    // Workouts saved before per-exercise 1RMs existed only kept the main
    // lifts (already converted to bench / squat / deadlift equivalents).
    final maxes = day['oneRepMaxes'];
    if (maxes is Map) {
      for (final (lift, name) in const [
        ('bench', 'Bench Press'),
        ('squat', 'Squat'),
        ('deadlift', 'Deadlift'),
      ]) {
        final v = maxes[lift];
        if (v is num) {
          consider(name, v.toDouble(), ExerciseMuscleResolver.fromName(name));
        }
      }
    }
  }

  // Exercise index → weighted average per muscle.
  final sum = <MuscleGroup, double>{};
  final weight = <MuscleGroup, double>{};
  best.forEach((name, e1rm) {
    final standard = standardFor(name);
    if (standard == null) return;
    final sexFactor = !female
        ? 1.0
        : standard.lower
        ? _femaleLower
        : _femaleUpper;
    final idx = e1rm / (standard.multiple * sexFactor);
    final worked = muscles[name]!;
    for (final (set, w) in [(worked.primary, 1.0), (worked.secondary, 0.5)]) {
      for (final m in set) {
        if (kUnscoredMuscles.contains(m)) continue;
        sum[m] = (sum[m] ?? 0) + idx * w;
        weight[m] = (weight[m] ?? 0) + w;
      }
    }
  });
  final index = {for (final m in sum.keys) m: sum[m]! / weight[m]!};
  if (index.length < kMinScoredMuscles) {
    return MuscleBalance(index: index, deviation: const {});
  }

  final sorted = index.values.toList()..sort();
  final mid = sorted.length ~/ 2;
  final median = sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
  return MuscleBalance(
    index: index,
    deviation: {for (final e in index.entries) e.key: e.value / median - 1},
  );
}

Set<MuscleGroup> _muscleSet(Object? raw) => {
  if (raw is List)
    for (final n in raw)
      if (MuscleGroup.byName(n.toString()) case final m?) m,
};

// ─── Tips ────────────────────────────────────────────────────────────────────

const Map<MuscleGroup, String> _suggestions = {
  MuscleGroup.chest: 'bench press, incline press or dips',
  MuscleGroup.shoulders: 'overhead press or lateral raises',
  MuscleGroup.biceps: 'curls or chin-ups',
  MuscleGroup.triceps: 'close-grip bench, dips or pushdowns',
  MuscleGroup.forearms: "farmer's carries or wrist curls",
  MuscleGroup.quads: 'squats, leg press or lunges',
  MuscleGroup.hamstrings: 'Romanian deadlifts or leg curls',
  MuscleGroup.glutes: 'hip thrusts or Romanian deadlifts',
  MuscleGroup.calves: 'standing or seated calf raises',
  MuscleGroup.lats: 'pull-ups or lat pulldowns',
  MuscleGroup.traps: 'shrugs or deadlifts',
  MuscleGroup.upperBack: 'rows or face pulls',
  MuscleGroup.lowerBack: 'back extensions or deadlifts',
  MuscleGroup.adductors: 'sumo squats or adductor machine',
  MuscleGroup.abductors: 'abductor machine or banded walks',
};

/// Short, actionable tips: opposing pairs that are out of balance first,
/// then the most lagging muscles.
List<String> balanceTips(MuscleBalance balance, {int max = 3}) {
  if (!balance.hasEnoughData) return const [];
  final idx = balance.index;
  final tips = <String>[];

  double? group(List<MuscleGroup> ms) {
    final v = [for (final m in ms) ?idx[m]];
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  for (final (aName, a, bName, b, bSuggest) in [
    (
      'chest',
      [MuscleGroup.chest],
      'back',
      [MuscleGroup.lats, MuscleGroup.upperBack],
      'rows or pull-ups',
    ),
    (
      'back',
      [MuscleGroup.lats, MuscleGroup.upperBack],
      'chest',
      [MuscleGroup.chest],
      _suggestions[MuscleGroup.chest]!,
    ),
    (
      'quads',
      [MuscleGroup.quads],
      'hamstrings',
      [MuscleGroup.hamstrings],
      _suggestions[MuscleGroup.hamstrings]!,
    ),
    (
      'hamstrings',
      [MuscleGroup.hamstrings],
      'quads',
      [MuscleGroup.quads],
      _suggestions[MuscleGroup.quads]!,
    ),
    (
      'biceps',
      [MuscleGroup.biceps],
      'triceps',
      [MuscleGroup.triceps],
      _suggestions[MuscleGroup.triceps]!,
    ),
    (
      'triceps',
      [MuscleGroup.triceps],
      'biceps',
      [MuscleGroup.biceps],
      _suggestions[MuscleGroup.biceps]!,
    ),
  ]) {
    final av = group(a);
    final bv = group(b);
    if (av == null || bv == null) continue;
    final ahead = av / bv - 1;
    if (ahead > 0.15) {
      tips.add(
        'Your $aName ${_isAre(aName)} ${(ahead * 100).round()}% ahead of your '
        '$bName. '
        'Add more $bSuggest to even it out.',
      );
    }
  }

  final lagging =
      balance.deviation.entries.where((e) => e.value < -0.2).toList()
        ..sort((x, y) => x.value.compareTo(y.value));
  for (final e in lagging) {
    final mentioned = tips.any(
      (t) => t.toLowerCase().contains(e.key.label.toLowerCase()),
    );
    if (mentioned) continue;
    tips.add(
      '${e.key.label} ${_isAre(e.key.label)} lagging '
      '${(-e.value * 100).round()}% behind your '
      'average. Try ${_suggestions[e.key] ?? 'more direct work'}.',
    );
  }
  return tips.take(math.max(0, max)).toList();
}

/// "is" or "are" for a muscle name: "chest is", "triceps are".
String _isAre(String muscle) =>
    muscle.toLowerCase().endsWith('s') ? 'are' : 'is';
