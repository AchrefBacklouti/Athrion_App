import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

class DailyTrackingService {
  static const String _calorieBoxName = 'daily_calories';
  static const String _workoutBoxName = 'daily_workouts';
  static const String _metaBoxName = 'daily_tracking_meta';
  static const String _dayOffsetKey = 'day_offset';
  static const String _currentStreakKey = 'current_streak';
  static const String _streakLastDateKey = 'streak_last_date';
  static final ValueNotifier<int> currentStreakListenable = ValueNotifier<int>(
    0,
  );

  // ── 1RM configuration ──────────────────────────────────────────
  // lift key -> { exercise name (lowercase) : ratio to the main lift }
  static const Map<String, Map<String, double>> _liftVariants = {
    'bench': {'bench press': 1.0},
    'squat': {'squat': 1.0, 'back squat': 1.0},
    'deadlift': {
      'deadlift': 1.0,
      'conventional deadlift': 1.0,
      'barbell deadlift': 1.0,
      'sumo deadlift': 1.0,
    },
  };

  static const double _maxEffectiveReps = 10; // above this: unreliable
  static const double _maxRir = 4; // RIR beyond this is a guess
  static const double _defaultRpe = 10; // missing RPE -> conservative
  static const int _maxSets = 50;

  static Future<void> init() async {
    await Hive.openBox<dynamic>(_calorieBoxName);
    await Hive.openBox<Map>(_workoutBoxName);
    final meta = await Hive.openBox<String>(_metaBoxName);
    await _rolloverIfNeeded(meta);
    await refreshCurrentStreak();
  }

  static int get currentStreak {
    final metadata = Hive.box<String>(_metaBoxName);
    return int.tryParse(metadata.get(_currentStreakKey) ?? '') ?? 0;
  }

  /// Counts consecutive local calendar days on which the app was opened.
  /// Repeated calls on the same day do not change the streak.
  static Future<int> refreshCurrentStreak({DateTime? now}) async {
    final metadata = Hive.box<String>(_metaBoxName);
    final storedStreak =
        int.tryParse(metadata.get(_currentStreakKey) ?? '') ?? 0;
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final todayKey = _dateKey(today);
    final lastDate = _tryDateFromKey(metadata.get(_streakLastDateKey) ?? '');

    if (lastDate != null && !today.isAfter(lastDate)) {
      currentStreakListenable.value = storedStreak;
      return storedStreak;
    }

    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final nextStreak = lastDate == null
        ? 1
        : (_dateKey(lastDate) == _dateKey(yesterday) ? storedStreak + 1 : 1);

    await metadata.put(_currentStreakKey, nextStreak.toString());
    await metadata.put(_streakLastDateKey, todayKey);
    currentStreakListenable.value = nextStreak;
    return nextStreak;
  }

  /// Current tracking date. The offset is used by the in-app day simulator.
  /// Uses calendar arithmetic (not Duration) so DST changes can't shift
  /// the date by one day.
  static DateTime get trackingDate {
    final meta = Hive.box<String>(_metaBoxName);
    final offset = int.tryParse(meta.get(_dayOffsetKey) ?? '0') ?? 0;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + offset);
  }

  static Future<DateTime> advanceToNextDay() async {
    final meta = Hive.box<String>(_metaBoxName);
    final offset = int.tryParse(meta.get(_dayOffsetKey) ?? '0') ?? 0;
    await meta.put(_dayOffsetKey, (offset + 1).toString());
    await _rolloverIfNeeded();
    return trackingDate;
  }

  static Future<void> _rolloverIfNeeded([Box<String>? meta]) async {
    final metadata = meta ?? Hive.box<String>(_metaBoxName);
    final today = _dateKey(trackingDate);
    if (metadata.get('last_date') == today) return;
    final calories = Hive.box<dynamic>(_calorieBoxName);
    // Don't overwrite calories that already exist for this day.
    if (!calories.containsKey(today)) {
      await calories.put(today, 0.0);
    }
    await metadata.put('last_date', today);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime? _tryDateFromKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  // ── Calories ───────────────────────────────────────────────────
  static Future<double> addCalories({
    required double calories,
    DateTime? date,
  }) async {
    await _rolloverIfNeeded();
    final key = _dateKey(date ?? trackingDate);
    final box = Hive.box<dynamic>(_calorieBoxName);
    final current = box.get(key);
    final updated = (current is num ? current.toDouble() : 0.0) + calories;
    await box.put(key, updated);
    return updated;
  }

  static double getCaloriesForDate(DateTime date) {
    final value = Hive.box<dynamic>(_calorieBoxName).get(_dateKey(date));
    return value is num ? value.toDouble() : 0.0;
  }

  /// Synchronous read. Rollover is handled in init()/addCalories();
  /// a missing key simply reads as 0.
  static double getTodayCalories() => getCaloriesForDate(trackingDate);

  // ── Workouts ───────────────────────────────────────────────────
  static Future<void> recordWorkout({
    required String planTitle,
    required String dayName,
    required int durationSeconds,
    required Map<String, Map<String, String>> inputs,
    DateTime? date,
  }) async {
    final workoutDate = date ?? trackingDate;
    final key = _dateKey(workoutDate);
    final exercises = <Map<String, dynamic>>[];
    final oneRepMaxes = <String, double>{};
    var totalVolume = 0.0;

    for (final entry in inputs.entries) {
      if (entry.key == '__meta__') continue;

      final match = _matchLift(entry.key);
      if (match != null) {
        final e = _bestOneRepMax(entry.value);
        if (e != null) {
          final mainLift = e / match.$2;
          if (mainLift > (oneRepMaxes[match.$1] ?? 0)) {
            oneRepMaxes[match.$1] = mainLift;
          }
        }
      }

      final stats = _exerciseStats(entry.value);
      totalVolume += stats.volume;
      exercises.add({
        'name': entry.key,
        'reps': stats.reps,
        'kg': stats.maxKg,
        'volume': stats.volume,
      });
    }

    final box = Hive.box<Map>(_workoutBoxName);
    final current = Map<String, dynamic>.from(box.get(key) ?? {});
    final sessions = (current['sessions'] is List)
        ? (current['sessions'] as List)
              .whereType<Map>()
              .map((s) => Map<String, dynamic>.from(s))
              .toList()
        : <Map<String, dynamic>>[];
    sessions.add({
      'planTitle': planTitle,
      'dayName': dayName,
      'durationSeconds': durationSeconds,
      'totalVolume': totalVolume,
      'exercises': exercises,
    });

    final merged = _readMaxes(current);
    oneRepMaxes.forEach((k, v) {
      if (v > (merged[k] ?? 0)) merged[k] = v;
    });

    await box.put(key, <String, dynamic>{
      'date': key,
      'sessions': sessions,
      'oneRepMaxes': merged,
    });
  }

  static List<Map<String, dynamic>> getWorkoutDays({required int days}) {
    final today = trackingDate;
    final cutoff = DateTime(today.year, today.month, today.day - (days - 1));
    final box = Hive.box<Map>(_workoutBoxName);
    final result = <Map<String, dynamic>>[];
    for (final entry in box.toMap().entries) {
      final date = _tryDateFromKey(entry.key.toString());
      if (date == null || date.isBefore(cutoff)) continue;
      final value = Map<String, dynamic>.from(entry.value);
      result.add({
        'date': date,
        'sessions': value['sessions'],
        'oneRepMaxes': _readMaxes(value),
      });
    }
    result.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );
    return result;
  }

  /// Reads per-lift 1RMs from a stored day, including the legacy
  /// `benchOneRepMax` field.
  static Map<String, double> _readMaxes(Map<dynamic, dynamic> day) {
    final result = <String, double>{};
    final raw = day['oneRepMaxes'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is num) result[k.toString()] = v.toDouble();
      });
    }
    final legacyBench = day['benchOneRepMax'];
    if (legacyBench is num) {
      result.putIfAbsent('bench', () => legacyBench.toDouble());
    }
    return result;
  }

  // ── Volume ─────────────────────────────────────────────────────
  /// Sums reps x kg over the per-set fields. Falls back to the top-level
  /// `reps`/`kg` fields only if the exercise has no per-set data.
  static ({int reps, double maxKg, double volume}) _exerciseStats(
    Map<String, String> fields,
  ) {
    var reps = 0;
    var maxKg = 0.0;
    var volume = 0.0;
    var foundSets = false;

    for (var set = 1; set <= _maxSets; set++) {
      final kg = _parseDouble(fields['set${set}_kg']);
      final r = int.tryParse(fields['set${set}_reps'] ?? '');
      if (kg == null || r == null || kg <= 0 || r <= 0) continue;
      foundSets = true;
      reps += r;
      volume += r * kg;
      if (kg > maxKg) maxKg = kg;
    }

    if (!foundSets) {
      reps = _firstNumber(fields['reps'] ?? '');
      maxKg = _firstDouble(fields['kg'] ?? '');
      volume = reps * maxKg;
    }
    return (reps: reps, maxKg: maxKg, volume: volume);
  }

  // ── 1RM estimation ─────────────────────────────────────────────
  /// Returns (liftKey, ratio) or null if this exercise doesn't count.
  static (String, double)? _matchLift(String exerciseName) {
    final name = exerciseName.trim().toLowerCase();
    for (final lift in _liftVariants.entries) {
      final ratio = lift.value[name];
      if (ratio != null) return (lift.key, ratio);
    }
    return null;
  }

  /// Brzycki on (reps + RIR). Continuous across the whole range, and
  /// capped at 10 effective reps where estimates get unreliable.
  static double? _setOneRepMax(double weight, int reps, double rpe) {
    if (weight <= 0 || reps <= 0 || rpe < 1 || rpe > 10) return null;
    final rir = (10 - rpe).clamp(0.0, _maxRir).toDouble();
    final eff = reps + rir;
    if (eff > _maxEffectiveReps) return null;
    if (eff <= 1) return weight;
    return weight * 36 / (37 - eff);
  }

  /// Best e1RM over all sets (not only the heaviest one).
  static double? _bestOneRepMax(Map<String, String> fields) {
    double? best;
    for (var set = 1; set <= _maxSets; set++) {
      final weight = _parseDouble(fields['set${set}_kg']);
      final reps = int.tryParse(fields['set${set}_reps'] ?? '');
      if (weight == null || reps == null) continue;
      final rpe = _parseDouble(fields['set${set}_rpe']) ?? _defaultRpe;
      final e = _setOneRepMax(weight, reps, rpe);
      if (e != null && (best == null || e > best)) best = e;
    }
    return best;
  }

  // ── Parsing helpers ────────────────────────────────────────────
  static int _firstNumber(String value) =>
      int.tryParse(RegExp(r'\d+').firstMatch(value)?.group(0) ?? '') ?? 0;

  static double _firstDouble(String value) {
    final normalized = value.replaceAll(',', '.');
    return double.tryParse(
          RegExp(r'\d+(?:\.\d+)?').firstMatch(normalized)?.group(0) ?? '',
        ) ??
        0.0;
  }

  static double? _parseDouble(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }
}
