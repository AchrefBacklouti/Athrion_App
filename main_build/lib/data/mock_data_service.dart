import 'dart:math' as math;

import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/weight_log_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Sample data (TEMPORARY)
//
// A year of realistic history so every graph scope (1M–1Y) and the Fitness
// Overview have something to show:
//   - Push/pull/legs 5–6× a week. Strength climbs steadily and then slows,
//     with lighter deload weeks every 8 weeks, a small dip after a missed
//     week, and flattens during the cut.
//   - Bodyweight: lean bulk for 8 months, then a cut, with day-to-day water
//     swings. Measurements every 4 weeks follow the same arc.
// Every day's data is derived from its date, so the history extends itself
// as days pass without rewriting what's stored. Everything is tagged and
// removed in one go:
//   - set [kUseMockData] to false → removed on the next launch.
// The first time it runs, data entered by hand before the samples existed
// is deleted (once only), so the graphs show the samples alone. Anything
// logged after that is kept.
// ─────────────────────────────────────────────────────────────────────────────

/// Set to false to remove all sample data on the next launch.
const bool kUseMockData = true;

/// Bump when the generator changes, to replace older sample data.
const int _version = 3;
const int _historyDays = 365;

// Phases, in days since the start of the sample history.
const int _cutStart = 240;
const int _vacationStart = 150;
const int _vacationDays = 7;

/// (name, starting e1RM kg, sets, reps). The RDL starts at 80% of the
/// deadlift, the ratio the app uses to estimate a deadlift from it, so both
/// pull and leg days give consistent deadlift points. Chest starts a little
/// ahead and back/calves behind, so the balance views have something to show.
const List<(String, List<(String, double, int, int)>)> _program = [
  (
    'Push',
    [
      ('Bench Press', 98, 4, 6),
      ('Overhead Press', 50, 3, 8),
      ('Incline Dumbbell Press', 28, 4, 10),
      ('Lateral Raise', 10, 3, 15),
      ('Tricep Pushdown', 36, 3, 12),
    ],
  ),
  (
    'Pull',
    [
      ('Deadlift', 125, 3, 5),
      ('Lat Pulldown', 47, 3, 10),
      ('Seated Cable Row', 50, 3, 10),
      ('Face Pull', 27, 3, 15),
      ('Barbell Curl', 36, 3, 10),
    ],
  ),
  (
    'Legs',
    [
      ('Squat', 105, 4, 6),
      ('Romanian Deadlift', 100, 3, 8),
      ('Leg Press', 200, 3, 10),
      ('Leg Curl', 50, 3, 12),
      ('Standing Calf Raise', 70, 4, 12),
    ],
  ),
];

class MockDataService {
  MockDataService._();

  static const String _metaBox = 'mock_data_meta';
  static const String _realClearedKey = 'real_data_cleared';

  /// Call once at startup, after the data services are initialised and
  /// before AchievementService (so sample XP doesn't trigger a level-up).
  static Future<void> sync() async {
    final meta = await Hive.openBox(_metaBox);
    if (!kUseMockData) {
      await removeAll();
      await meta.clear();
      return;
    }
    final today = _day(DailyTrackingService.trackingDate);
    if (meta.get('version') != _version || meta.get('anchor') == null) {
      await removeAll();
      await meta.put('version', _version);
      await meta.put(
        'anchor',
        today.subtract(const Duration(days: _historyDays)).toIso8601String(),
      );
    }
    if (meta.get(_realClearedKey) != true) {
      await removeRealData();
      await meta.put(_realClearedKey, true);
    }
    final anchor = _day(DateTime.parse(meta.get('anchor') as String));
    await _syncWorkouts(anchor, today);
    await _syncWeights(anchor, today);
    await _syncMeasurements(anchor, today);
  }

  /// Deletes the user's own workouts, weigh-ins, measurements and
  /// recovery state, keeping only the samples. Can't be undone.
  static Future<void> removeRealData() async {
    await DailyTrackingService.removeRealWorkouts();
    await WeightLogService.removeReal();
    await BodyMeasurementService.removeReal();
    await MuscleRecoveryService.clear();
  }

  static Future<void> removeAll() async {
    await DailyTrackingService.removeMockWorkouts();
    await WeightLogService.removeMock();
    await BodyMeasurementService.removeMock();
  }

  // ── Shared curves ──────────────────────────────────────────────

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Same random numbers for the same date on every run.
  static math.Random _rngFor(DateTime date, int salt) {
    final n = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(2000)).inDays;
    return math.Random(n * 7919 + salt);
  }

  /// 0→1, slow at both ends.
  static double _ease(double x) {
    final t = x.clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static bool _onVacation(int t) =>
      t >= _vacationStart && t < _vacationStart + _vacationDays;

  /// Every 8th week is a lighter deload week.
  static bool _deloadWeek(int t) => (t ~/ 7) % 8 == 7;

  /// Strength relative to the start: steady gains that slow down,
  /// flatter during the cut, and a small dip after the missed week that
  /// is regained over three weeks.
  static double _strength(int t) {
    // ~+11% by month 6 and ~+17% by month 12, the cut included.
    double gain(int d) => 0.3 * (1 - math.exp(-d / 400));
    var f = 1 + gain(t);
    if (t > _cutStart) f -= (gain(t) - gain(_cutStart)) * 0.3;
    const back = _vacationStart + _vacationDays;
    if (t >= back && t < back + 21) f -= 0.03 * (1 - (t - back) / 21);
    return f;
  }

  // ── Workouts ───────────────────────────────────────────────────

  /// Weight for [reps] at [rpe] given an e1RM, using the inverse of the
  /// app's own estimator (Brzycki on reps + reps in reserve, in reserve
  /// capped at 4), so every set points back to the same e1RM and the graph
  /// only moves when strength does.
  static double _loadFor(double e1rm, int reps, int rpe) {
    final eff = reps + math.min(4, 10 - rpe);
    if (eff <= 1) return e1rm;
    // Above 10 effective reps the app switches to O'Conner.
    return eff <= 10 ? e1rm * (37 - eff) / 36 : e1rm / (1 + eff / 40);
  }

  static double _round(double kg) {
    // Big plates on heavy lifts, small ones and pins on lighter work.
    final step = kg < 20
        ? 1.0
        : kg < 60
        ? 1.25
        : 2.5;
    return (kg / step).round() * step;
  }

  static Future<void> _syncWorkouts(DateTime anchor, DateTime today) async {
    final recent =
        <
          (
            List<Map<String, dynamic>>,
            Map<String, Map<String, String>>,
            DateTime,
          )
        >[];
    var rotation = 0;

    for (
      var date = anchor;
      date.isBefore(today);
      date = _day(date.add(const Duration(hours: 36)))
    ) {
      final t = date.difference(anchor).inDays;
      final rng = _rngFor(date, 1);
      final train =
          !_onVacation(t) &&
          // Push/pull/legs twice a week (Mon–Sat), Sunday off, and the
          // odd missed session.
          date.weekday != DateTime.sunday &&
          rng.nextDouble() > 0.1;
      if (!train) continue;

      final (dayName, exercises) = _program[rotation % _program.length];
      rotation++;

      final deload = _deloadWeek(t);
      final level = _strength(t);
      // Some days you're just stronger than others.
      final form = 0.988 + rng.nextDouble() * 0.024;
      final inputs = <String, Map<String, String>>{};
      for (final (name, start, sets, reps) in exercises) {
        // Deloads are lighter weight at a lower RPE, which the estimate
        // accounts for, so they don't show up as a drop in strength.
        final e1rm = start * level * form;
        final setCount = deload ? math.max(2, sets - 1) : sets;
        final fields = <String, String>{};
        for (var s = 1; s <= setCount; s++) {
          // Effort climbs through the sets; deloads stay easy.
          final rpe = deload
              ? 6 + rng.nextInt(2)
              : math.min(10, 6 + s + rng.nextInt(2));
          final kg = _round(_loadFor(e1rm, reps, rpe));
          fields
            ..['set${s}_kg'] = kg.toString()
            ..['set${s}_reps'] = reps.toString()
            // About one set in six left unrated, like real logs.
            ..['set${s}_rpe'] = rng.nextInt(6) == 0 ? '0' : rpe.toString()
            ..['set${s}_checked'] = 'true';
        }
        inputs[name] = fields;
      }
      final planExercises = [
        for (final (name, _, _, _) in exercises) {'name': name},
      ];
      final finishedAt = date.add(
        Duration(hours: 17 + rng.nextInt(3), minutes: rng.nextInt(60)),
      );
      if (today.difference(date).inDays <= 3) {
        recent.add((planExercises, inputs, finishedAt));
      }
      if (DailyTrackingService.hasWorkoutOn(date)) continue;
      await DailyTrackingService.recordWorkout(
        planTitle: 'Sample PPL',
        dayName: dayName,
        durationSeconds: (50 + rng.nextInt(25)) * 60,
        inputs: inputs,
        planExercises: planExercises,
        date: date,
        completedAt: finishedAt,
        mock: true,
      );
    }

    // Recent sessions colour the recovery map, unless the user already
    // has their own recovery data.
    if (MuscleRecoveryService.allStates().isEmpty) {
      for (final (exercises, inputs, at) in recent) {
        await MuscleRecoveryService.recordWorkout(
          exercises: exercises,
          inputs: inputs,
          date: at,
        );
      }
    }
  }

  // ── Weigh-ins ──────────────────────────────────────────────────

  /// Lean bulk 76 → 80 kg over 8 months, then a cut to ~77.4 kg.
  static double _bodyweight(int t) => t <= _cutStart
      ? 76.0 + 4.0 * _ease(t / _cutStart)
      : 80.0 - 2.6 * _ease((t - _cutStart) / (_historyDays - _cutStart));

  static Future<void> _syncWeights(DateTime anchor, DateTime today) async {
    final entries = <WeightEntry>[];
    for (
      var date = anchor;
      !date.isAfter(today);
      date = _day(date.add(const Duration(hours: 36)))
    ) {
      final rng = _rngFor(date, 2);
      // Weighs in on ~3 of 5 days; today is left for the user.
      if (date == today || rng.nextDouble() > 0.6) continue;
      final t = date.difference(anchor).inDays;
      // Water and food swings: roughly ±0.6 kg, a bit heavier after the
      // weekend.
      final water = (rng.nextDouble() + rng.nextDouble() - 1) * 0.6;
      final weekend = date.weekday == DateTime.monday ? 0.35 : 0.0;
      final w = _bodyweight(t) + water + weekend;
      entries.add(WeightEntry(date, double.parse(w.toStringAsFixed(1))));
    }
    await WeightLogService.putMock(entries);
  }

  // ── Body measurements ──────────────────────────────────────────

  /// site → (start, change during the bulk, change during the cut), cm.
  /// Net growth roughly follows each area's training volume, with calves
  /// responding worse and chest/arms a bit better, so the calibration
  /// learns believable multipliers.
  /// The left arm stays ~3.5% bigger, so the asymmetry flag shows.
  static const Map<MeasureSite, (double, double, double)> _sites = {
    MeasureSite.chest: (101.0, 3.6, -0.8),
    MeasureSite.shoulders: (117.0, 5.4, -0.8),
    MeasureSite.waist: (82.0, 3.5, -3.8),
    MeasureSite.hips: (97.0, 2.0, -1.5),
    MeasureSite.armLeft: (35.8, 1.2, -0.3),
    MeasureSite.armRight: (34.6, 1.15, -0.3),
    MeasureSite.forearmLeft: (29.5, 0.55, -0.15),
    MeasureSite.forearmRight: (29.4, 0.55, -0.15),
    MeasureSite.thighLeft: (57.0, 1.5, -0.4),
    MeasureSite.thighRight: (57.1, 1.5, -0.4),
    MeasureSite.calfLeft: (37.5, 0.75, -0.15),
    MeasureSite.calfRight: (37.4, 0.75, -0.15),
    MeasureSite.wrist: (17.5, 0.0, 0.0),
  };

  static double _phase(int t, double bulk, double cut) =>
      bulk * _ease(t / _cutStart) +
      cut * _ease((t - _cutStart) / (_historyDays - _cutStart));

  static Future<void> _syncMeasurements(DateTime anchor, DateTime today) async {
    // Once the user measures themselves, sample sessions would distort
    // their trends and calibration.
    if (BodyMeasurementService.hasReal) {
      await BodyMeasurementService.removeMock();
      return;
    }
    for (var t = 0; ; t += 28) {
      final date = _day(anchor.add(Duration(days: t, hours: 12)));
      if (date.isAfter(today)) break;
      if (BodyMeasurementService.hasSessionOn(date)) continue;
      final rng = _rngFor(date, 3);
      await BodyMeasurementService.save(
        date: date,
        readings: {
          for (final MapEntry(key: site, value: (start, bulk, cut))
              in _sites.entries)
            site: [
              for (var i = 0; i < 2; i++)
                double.parse(
                  (start +
                          _phase(t, bulk, cut) +
                          (rng.nextDouble() - 0.5) * 0.3)
                      .toStringAsFixed(1),
                ),
            ],
        },
        bodyFatPercent: double.parse(
          (15 + _phase(t, 3.0, -3.5) + (rng.nextDouble() - 0.5) * 0.4)
              .toStringAsFixed(1),
        ),
        mock: true,
      );
    }
  }
}
