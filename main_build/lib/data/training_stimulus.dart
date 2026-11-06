import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Training volume (effective sets)
//
// 1. Each done set is weighted by how close to failure it was (RPE → reps in
//    reserve) and down-weighted below 5 reps.
// 2. An exercise counts fully for its main muscles and half for secondary
//    ones (the same matrix as muscle balance and recovery).
// 3. Weekly effective sets over the last 4 weeks are compared with a target
//    range, after a per-muscle responsiveness multiplier learned from body
//    measurements (1.0 until there is enough history).
// 4. A confidence level says how much data backs the result.
// ALL CONSTANTS ARE STARTING POINTS — tune them.
// ─────────────────────────────────────────────────────────────────────────────

const int kStimulusWindowDays = 28;

/// History looked at for the confidence level.
const int kHistoryWindowDays = 84; // 12 weeks

/// Productive range of weekly effective sets per muscle.
const double kTargetLow = 10;
const double kTargetHigh = 20;

const double kSecondaryShare = 0.5;

/// Proximity-to-failure curve, by reps in reserve.
const Map<int, double> _rirWeight = {0: 1.0, 1: 1.0, 2: 0.9, 3: 0.7};

/// RPE 6 or lower (4+ in reserve). People misjudge how far from failure
/// they are once it's more than ~3 reps, so all of these count the same.
const double kEasySetWeight = 0.3;

/// Set without an RPE: assume a typical working set (about 2–3 in reserve).
const double kUnratedSetWeight = 0.8;

/// Sets under 5 reps give less growth stimulus per set.
const int kLowRepThreshold = 5;
const double kLowRepFactor = 0.6;

/// Stimulus of one set (0–1).
double setStimulus({required int reps, double? rpe}) {
  if (reps <= 0) return 0;
  double w;
  if (rpe == null || rpe < 1 || rpe > 10) {
    w = kUnratedSetWeight;
  } else {
    final rir = math.max(0, (10 - rpe).round());
    w = _rirWeight[rir] ?? kEasySetWeight;
  }
  if (reps < kLowRepThreshold) w *= kLowRepFactor;
  return w;
}

enum StimulusBand { none, low, adequate, high }

const Color kVolumeLow = Color(0xFF81D4FA);
const Color kVolumeAdequate = Color(0xFF68F868);
const Color kVolumeHigh = Color(0xFFFFA726);
const Color kVolumeNone = Color(0xFF8A8F98);

StimulusBand bandFor(double? weeklySets) {
  if (weeklySets == null || weeklySets <= 0) return StimulusBand.none;
  if (weeklySets < kTargetLow) return StimulusBand.low;
  if (weeklySets > kTargetHigh) return StimulusBand.high;
  return StimulusBand.adequate;
}

Color volumeColor(StimulusBand band) => switch (band) {
  StimulusBand.none => kVolumeNone,
  StimulusBand.low => kVolumeLow,
  StimulusBand.adequate => kVolumeAdequate,
  StimulusBand.high => kVolumeHigh,
};

String bandLabel(StimulusBand band) => switch (band) {
  StimulusBand.none => 'Not trained',
  StimulusBand.low => 'Low',
  StimulusBand.adequate => 'Adequate',
  StimulusBand.high => 'High',
};

// ─── Raw stimulus ────────────────────────────────────────────────────────────

class StimulusTotals {
  /// Effective sets per muscle per week over the window.
  final Map<MuscleGroup, double> weekly;

  /// Done sets logged in the window, and how many of them had an RPE.
  final int sets;
  final int ratedSets;

  /// Distinct weeks (in the days given) with logged sets.
  final int weeksOfHistory;

  const StimulusTotals({
    required this.weekly,
    required this.sets,
    required this.ratedSets,
    required this.weeksOfHistory,
  });

  double get ratedShare => sets == 0 ? 0 : ratedSets / sets;
}

/// [days] as returned by `DailyTrackingService.getWorkoutDays`. Stimulus is
/// averaged over the [windowDays] up to [today]; history weeks are counted
/// over all of [days]. Workouts saved before per-set logging are skipped.
StimulusTotals computeStimulus(
  List<Map<String, dynamic>> days, {
  required DateTime today,
  int windowDays = kStimulusWindowDays,
}) {
  final end = DateTime(today.year, today.month, today.day);
  final start = end.subtract(Duration(days: windowDays - 1));
  final total = <MuscleGroup, double>{};
  final weeks = <int>{};
  var sets = 0;
  var rated = 0;

  for (final day in days) {
    final date = day['date'];
    if (date is! DateTime) continue;
    final inWindow = !date.isBefore(start) && !date.isAfter(end);
    for (final s in (day['sessions'] as List?) ?? const []) {
      if (s is! Map) continue;
      for (final ex in (s['exercises'] as List?) ?? const []) {
        if (ex is! Map) continue;
        final setList = ex['sets'];
        if (setList is! List || setList.isEmpty) continue;
        weeks.add(end.difference(date).inDays ~/ 7);
        if (!inWindow) continue;

        final worked = _musclesOf(ex);
        if (worked.isEmpty) continue;
        var stimulus = 0.0;
        for (final set in setList) {
          if (set is! Map) continue;
          final reps = (set['reps'] as num?)?.toInt() ?? 0;
          final rpe = (set['rpe'] as num?)?.toDouble();
          if (reps <= 0) continue;
          sets++;
          if (rpe != null) rated++;
          stimulus += setStimulus(reps: reps, rpe: rpe);
        }
        for (final m in worked.primary) {
          total[m] = (total[m] ?? 0) + stimulus;
        }
        for (final m in worked.secondary) {
          total[m] = (total[m] ?? 0) + stimulus * kSecondaryShare;
        }
      }
    }
  }

  final weeksInWindow = windowDays / 7;
  return StimulusTotals(
    weekly: {for (final e in total.entries) e.key: e.value / weeksInWindow},
    sets: sets,
    ratedSets: rated,
    weeksOfHistory: weeks.length,
  );
}

ExerciseMuscles _musclesOf(Map ex) {
  Set<MuscleGroup> parse(Object? raw) => {
    if (raw is List)
      for (final n in raw)
        if (MuscleGroup.byName(n.toString()) case final m?) m,
  };
  final primary = parse(ex['primary']);
  if (primary.isEmpty) {
    return ExerciseMuscleResolver.fromName(ex['name']?.toString() ?? '');
  }
  return ExerciseMuscles(primary, parse(ex['secondary']));
}

// ─── Calibration ─────────────────────────────────────────────────────────────

/// Measurement history needed before any multiplier moves off 1.0.
const int kCalibrationMinDays = 56; // 8 weeks

/// Hard bounds on the multiplier.
const double kMinResponsiveness = 0.7;
const double kMaxResponsiveness = 1.3;

/// Shrinkage: weight on the data is weeks / (weeks + this), so 8 weeks
/// moves a multiplier 25% of the way from 1.0, 12 weeks 33%.
const double kShrinkageWeeks = 24;

/// Readings within this many days of the first/last session are averaged.
const int kCalibrationEdgeDays = 14;

/// Below this average growth there's nothing to compare.
const double kMinMeanGrowth = 0.01;

class Calibration {
  /// Per-muscle multiplier (only muscles that could be calibrated).
  final Map<MuscleGroup, double> multipliers;

  /// Why nothing was calibrated, if so.
  final String? reason;
  const Calibration(this.multipliers, [this.reason]);

  double of(MuscleGroup m) => multipliers[m] ?? 1.0;
}

/// Compares each region's size change with the stimulus modelled for it
/// over the same period. Muscles that grew more than their share of the
/// stimulus predicts get a multiplier above 1 (they respond well), and
/// vice versa. Per user and muscle, never per exercise.
Calibration calibrate({
  required List<BodyMeasurement> history,
  required Map<MuscleGroup, double> stimulus,
}) {
  if (history.length < 2) {
    return const Calibration({}, 'Needs body measurements over 8+ weeks.');
  }
  final first = history.first.date;
  final last = history.last.date;
  final span = last.difference(first).inDays;
  if (span < kCalibrationMinDays) {
    final weeksLeft = ((kCalibrationMinDays - span) / 7).ceil();
    return Calibration(
      const {},
      'Keep measuring: about $weeksLeft more '
      '${weeksLeft == 1 ? 'week' : 'weeks'} of history needed.',
    );
  }

  double? edgeAvg(MeasureSite site, bool atStart) {
    final v = [
      for (final m in history)
        if ((atStart
                ? m.date.difference(first).inDays
                : last.difference(m.date).inDays) <=
            kCalibrationEdgeDays)
          ?m[site],
    ];
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  double? growth(MeasureSite site) {
    final a = edgeAvg(site, true);
    final b = edgeAvg(site, false);
    return a == null || b == null || a == 0 ? null : b / a - 1;
  }

  // Fat control: if the waist grew as fast as the limbs, don't learn.
  final waist = growth(MeasureSite.waist);

  // Regions: each muscle-reflecting site (left/right pairs averaged).
  final regions = <String, (Set<MuscleGroup>, double)>{};
  final byRegion = <String, List<double>>{};
  for (final site in MeasureSite.values) {
    if (site.muscles.isEmpty) continue;
    final g = growth(site);
    if (g == null) continue;
    final key = site.limb ?? site.name;
    byRegion.putIfAbsent(key, () => []).add(g);
    regions[key] = (site.muscles, 0);
  }
  byRegion.forEach((k, v) {
    regions[k] = (regions[k]!.$1, v.reduce((a, b) => a + b) / v.length);
  });

  double regionStimulus(Set<MuscleGroup> ms) =>
      ms.map((m) => stimulus[m] ?? 0).reduce((a, b) => a + b) / ms.length;

  final usable = {
    for (final e in regions.entries)
      if (regionStimulus(e.value.$1) > 0) e.key: e.value,
  };
  if (usable.length < 2) {
    return const Calibration(
      {},
      'Measure at least two trained areas (e.g. arms and thighs).',
    );
  }
  final meanGrowth =
      usable.values.map((r) => r.$2).reduce((a, b) => a + b) / usable.length;
  if (waist != null && waist > 0 && waist >= meanGrowth) {
    return const Calibration(
      {},
      'Waist grew as fast as your limbs, so the gains may be partly fat. '
      'Not adjusting yet.',
    );
  }
  if (meanGrowth < kMinMeanGrowth) {
    return const Calibration({}, 'Not enough size change yet to compare.');
  }
  final meanStimulus =
      usable.values.map((r) => regionStimulus(r.$1)).reduce((a, b) => a + b) /
      usable.length;

  final weeks = span / 7;
  final k = weeks / (weeks + kShrinkageWeeks);
  final result = <MuscleGroup, double>{};
  for (final (muscles, g) in usable.values) {
    final relGrowth = g / meanGrowth;
    final relStimulus = regionStimulus(muscles) / meanStimulus;
    final raw = relGrowth / relStimulus;
    final m = (1 + k * (raw - 1)).clamp(kMinResponsiveness, kMaxResponsiveness);
    for (final muscle in muscles) {
      result[muscle] = m;
    }
  }
  return Calibration(result);
}

// ─── Confidence ──────────────────────────────────────────────────────────────

enum ConfidenceLevel { low, medium, high }

class Confidence {
  /// 0–1.
  final double score;
  final List<String> reasons;
  const Confidence(this.score, this.reasons);

  ConfidenceLevel get level => score >= 0.7
      ? ConfidenceLevel.high
      : score >= 0.4
      ? ConfidenceLevel.medium
      : ConfidenceLevel.low;

  String get label => switch (level) {
    ConfidenceLevel.low => 'Low confidence',
    ConfidenceLevel.medium => 'Medium confidence',
    ConfidenceLevel.high => 'High confidence',
  };
}

/// Weeks of history (50%), share of sets with an RPE (30%), and how recent
/// the last body measurement is (20%).
Confidence confidenceFor({
  required int weeksOfHistory,
  required double ratedShare,
  required int? daysSinceMeasurement,
}) {
  final history = (weeksOfHistory / 12).clamp(0.0, 1.0);
  final measured = switch (daysSinceMeasurement) {
    null => 0.0,
    <= 14 => 1.0,
    <= 42 => 0.5,
    _ => 0.2,
  };
  final score = 0.5 * history + 0.3 * ratedShare + 0.2 * measured;
  return Confidence(score, [
    '$weeksOfHistory ${weeksOfHistory == 1 ? 'week' : 'weeks'} of logged sets',
    'RPE on ${(ratedShare * 100).round()}% of sets',
    switch (daysSinceMeasurement) {
      null => 'No body measurements yet',
      0 => 'Measured today',
      1 => 'Measured yesterday',
      final d => 'Measured $d days ago',
    },
  ]);
}

// ─── Report ──────────────────────────────────────────────────────────────────

class TrainingVolume {
  final StimulusTotals totals;
  final Calibration calibration;
  final Confidence confidence;

  const TrainingVolume({
    required this.totals,
    required this.calibration,
    required this.confidence,
  });

  /// Weekly effective sets after the responsiveness multiplier.
  double? adjusted(MuscleGroup m) {
    final v = totals.weekly[m];
    return v == null ? null : v * calibration.of(m);
  }

  StimulusBand band(MuscleGroup m) => bandFor(adjusted(m));

  bool get hasData => totals.weekly.isNotEmpty;
}

TrainingVolume buildTrainingVolume({
  required List<Map<String, dynamic>> days,
  required List<BodyMeasurement> measurements,
  required DateTime today,
}) {
  final totals = computeStimulus(days, today: today);

  // Calibration compares with the stimulus over the measured period.
  var calibration = const Calibration({}, 'Needs body measurements.');
  if (measurements.length >= 2) {
    final span =
        measurements.last.date.difference(measurements.first.date).inDays + 1;
    final periodStimulus = computeStimulus(
      days,
      today: measurements.last.date,
      windowDays: math.max(span, 7),
    ).weekly;
    calibration = calibrate(history: measurements, stimulus: periodStimulus);
  }

  final lastMeasured = measurements.isEmpty ? null : measurements.last.date;
  final day = DateTime(today.year, today.month, today.day);
  return TrainingVolume(
    totals: totals,
    calibration: calibration,
    confidence: confidenceFor(
      weeksOfHistory: totals.weeksOfHistory,
      ratedShare: totals.ratedShare,
      daysSinceMeasurement: lastMeasured == null
          ? null
          : day.difference(lastMeasured).inDays.clamp(0, 9999),
    ),
  );
}

/// The user's training volume from stored workouts and measurements.
TrainingVolume currentTrainingVolume() {
  final measurements = BodyMeasurementService.history();
  var days = kHistoryWindowDays;
  if (measurements.isNotEmpty) {
    final back = DailyTrackingService.trackingDate
        .difference(measurements.first.date)
        .inDays;
    days = math.max(days, back + 1);
  }
  return buildTrainingVolume(
    days: DailyTrackingService.getWorkoutDays(days: days),
    measurements: measurements,
    today: DailyTrackingService.trackingDate,
  );
}

// ─── Ratio checks ────────────────────────────────────────────────────────────

/// Opposing groups whose weekly volume is more than 1.5× apart.
List<String> volumeRatioTips(TrainingVolume v) {
  double sum(List<MuscleGroup> ms) =>
      ms.map((m) => v.totals.weekly[m] ?? 0).reduce((a, b) => a + b);
  final tips = <String>[];
  for (final (aName, a, bName, b) in [
    (
      'pushing (chest, shoulders)',
      [MuscleGroup.chest, MuscleGroup.shoulders],
      'pulling (lats, upper back)',
      [MuscleGroup.lats, MuscleGroup.upperBack],
    ),
    ('quads', [MuscleGroup.quads], 'hamstrings', [MuscleGroup.hamstrings]),
  ]) {
    final av = sum(a);
    final bv = sum(b);
    if (av <= 0 && bv <= 0) continue;
    if (bv <= 0 || av / bv > 1.5) {
      tips.add(
        'You do much more $aName than $bName. '
        'Add a few sets of $bName each week.',
      );
    } else if (av <= 0 || bv / av > 1.5) {
      tips.add(
        'You do much more $bName than $aName. '
        'Add a few sets of $aName each week.',
      );
    }
  }
  return tips;
}
