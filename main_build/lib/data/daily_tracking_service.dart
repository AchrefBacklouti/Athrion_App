import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';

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

  /// Bumped every time a workout is recorded.
  static final ValueNotifier<int> workoutsChanged = ValueNotifier<int>(0);

  // ── 1RM configuration ──────────────────────────────────────────
  // lift key -> { normalized exercise name : ratio to the main lift }
  // Names go through _normalizeExerciseName first, so "Squats",
  // "Barbell Back Squat" and "Barbell Full Squat" all become "squat".
  // A ratio below 1 converts a lighter variant into an estimate of the main
  // lift (main = variant e1RM / ratio).
  static const double _rdlToDeadlift = 0.8; // RDL ≈ 80% of a deadlift
  static const Map<String, Map<String, double>> _liftVariants = {
    'bench': {'bench press': 1.0},
    'squat': {'squat': 1.0},
    'deadlift': {
      'deadlift': 1.0,
      'sumo deadlift': 1.0,
      // "Romanian Deadlift", "Barbell Romanian Deadlift (RDL)", "RDL".
      'romanian deadlift': _rdlToDeadlift,
      'romanian deadlift rdl': _rdlToDeadlift,
      'rdl': _rdlToDeadlift,
    },
  };

  // Words that don't change which lift it is (equipment / stance defaults).
  static const Set<String> _ignoredNameWords = {
    'barbell',
    'bb',
    'back',
    'full',
    'flat',
    'conventional',
  };
  static const Map<String, String> _nameWordAliases = {
    'squats': 'squat',
    'deadlifts': 'deadlift',
    'benchpress': 'bench press',
  };

  static const double _maxEffectiveReps = 10; // above this: O'Conner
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

    /// The plan's exercise maps, used to store which muscles each one
    /// works (for muscle balance). Falls back to the exercise name.
    List<Map<String, dynamic>> planExercises = const [],

    /// `PlanCategory.name` of the plan (e.g. 'cardio'), if it has one.
    String? planCategory,

    /// Marks generated sample data, so [removeMockWorkouts] can drop it.
    bool mock = false,

    /// When the workout finished. Defaults to the tracking date at the
    /// current time of day.
    DateTime? completedAt,
  }) async {
    final workoutDate = date ?? trackingDate;
    final now = DateTime.now();
    final finishedAt =
        completedAt ??
        DateTime(
          workoutDate.year,
          workoutDate.month,
          workoutDate.day,
          now.hour,
          now.minute,
          now.second,
        );
    final key = _dateKey(workoutDate);
    final exercises = <Map<String, dynamic>>[];
    final oneRepMaxes = <String, double>{};
    var totalVolume = 0.0;

    final sourceByName = {
      for (final e in planExercises) (e['name']?.toString() ?? '').trim(): e,
    };

    for (final entry in inputs.entries) {
      if (entry.key == '__meta__') continue;

      final e1rm = _bestOneRepMax(entry.value);
      final source = sourceByName[entry.key.trim()];
      final muscles = source != null
          ? ExerciseMuscleResolver.resolve(source)
          : ExerciseMuscleResolver.fromName(entry.key);

      final match = _matchLift(entry.key);
      if (match != null) {
        final e = e1rm;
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
        // Best estimated 1RM and muscles worked, for muscle balance.
        if (e1rm != null) 'e1rm': e1rm,
        'primary': [for (final m in muscles.primary) m.name],
        'secondary': [for (final m in muscles.secondary) m.name],
        // Done sets, for the effective-set (training volume) model.
        'sets': completedSets(entry.value),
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
      'completedAt': finishedAt.toIso8601String(),
      if (planCategory != null) 'planCategory': planCategory,
      if (mock) 'mock': true,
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
    workoutsChanged.value++;
  }

  /// True if [date] already has a workout that isn't sample data.
  static bool hasRealWorkoutOn(DateTime date) {
    final raw = Hive.box<Map>(_workoutBoxName).get(_dateKey(date));
    final sessions = raw?['sessions'];
    if (sessions is! List) return false;
    return sessions.any((s) => s is Map && s['mock'] != true);
  }

  /// True if any sample-data workout is stored.
  static bool get hasMockWorkouts => Hive.box<Map>(_workoutBoxName).values.any(
    (day) =>
        day['sessions'] is List &&
        (day['sessions'] as List).any((s) => s is Map && s['mock'] == true),
  );

  /// True if [date] has any workout stored, sample data included.
  static bool hasWorkoutOn(DateTime date) {
    final sessions = Hive.box<Map>(
      _workoutBoxName,
    ).get(_dateKey(date))?['sessions'];
    return sessions is List && sessions.isNotEmpty;
  }

  /// Deletes sample-data sessions; days left empty are removed. A day's
  /// 1RMs are rebuilt from the sessions that remain.
  static Future<void> removeMockWorkouts() => _removeSessions(mock: true);

  /// Deletes every workout that ISN'T sample data (and old-format days),
  /// leaving only the samples.
  static Future<void> removeRealWorkouts() => _removeSessions(mock: false);

  static Future<void> _removeSessions({required bool mock}) async {
    final box = Hive.box<Map>(_workoutBoxName);
    var changed = false;
    for (final key in box.keys.toList()) {
      final day = Map<String, dynamic>.from(box.get(key) ?? const {});
      final sessions = day['sessions'];
      if (sessions is! List) {
        // Days saved before sessions existed are real data.
        if (!mock) {
          await box.delete(key);
          changed = true;
        }
        continue;
      }
      final kept = [
        for (final s in sessions)
          if (s is Map && (s['mock'] == true) != mock) s,
      ];
      if (kept.length == sessions.length) continue;
      changed = true;
      if (kept.isEmpty) {
        await box.delete(key);
        continue;
      }
      final maxes = <String, double>{};
      for (final s in kept) {
        for (final ex in (s['exercises'] as List?) ?? const []) {
          if (ex is! Map) continue;
          final e1rm = (ex['e1rm'] as num?)?.toDouble();
          final match = _matchLift(ex['name']?.toString() ?? '');
          if (e1rm == null || match == null) continue;
          final v = e1rm / match.$2;
          if (v > (maxes[match.$1] ?? 0)) maxes[match.$1] = v;
        }
      }
      await box.put(key, {...day, 'sessions': kept, 'oneRepMaxes': maxes});
    }
    if (changed) workoutsChanged.value++;
  }

  /// Every recorded workout day, oldest first.
  static List<Map<String, dynamic>> getAllWorkoutDays() =>
      _workoutDaysFrom(null);

  static List<Map<String, dynamic>> getWorkoutDays({required int days}) {
    final today = trackingDate;
    return _workoutDaysFrom(
      DateTime(today.year, today.month, today.day - (days - 1)),
    );
  }

  static List<Map<String, dynamic>> _workoutDaysFrom(DateTime? cutoff) {
    final box = Hive.box<Map>(_workoutBoxName);
    final result = <Map<String, dynamic>>[];
    for (final entry in box.toMap().entries) {
      final date = _tryDateFromKey(entry.key.toString());
      if (date == null || (cutoff != null && date.isBefore(cutoff))) continue;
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
  /// Sums reps x kg over the completed per-set fields. Falls back to the
  /// top-level `reps`/`kg` fields only if the exercise has no per-set data.
  static ({int reps, double maxKg, double volume}) _exerciseStats(
    Map<String, String> fields,
  ) {
    var reps = 0;
    var maxKg = 0.0;
    var volume = 0.0;
    var hasSetData = false;

    for (var set = 1; set <= _maxSets; set++) {
      if (fields.containsKey('set${set}_reps')) hasSetData = true;
      if (!_isSetDone(fields, set)) continue;
      final kg = _parseDouble(fields['set${set}_kg']);
      final r = int.tryParse(fields['set${set}_reps'] ?? '');
      if (kg == null || r == null || kg <= 0 || r <= 0) continue;
      reps += r;
      volume += r * kg;
      if (kg > maxKg) maxKg = kg;
    }

    if (!hasSetData) {
      reps = _firstNumber(fields['reps'] ?? '');
      maxKg = _firstDouble(fields['kg'] ?? '');
      volume = reps * maxKg;
    }
    return (reps: reps, maxKg: maxKg, volume: volume);
  }

  // ── 1RM estimation ─────────────────────────────────────────────
  /// Returns (liftKey, ratio) or null if this exercise doesn't count.
  static (String, double)? _matchLift(String exerciseName) {
    final name = _normalizeExerciseName(exerciseName);
    for (final lift in _liftVariants.entries) {
      final ratio = lift.value[name];
      if (ratio != null) return (lift.key, ratio);
    }
    return null;
  }

  /// Lowercases, drops punctuation, numbers (e.g. "4×5") and equipment
  /// words, and singularizes, so library/AI/user names line up.
  static String _normalizeExerciseName(String exerciseName) {
    return exerciseName
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty && !w.contains(RegExp(r'\d')))
        .map((w) => _nameWordAliases[w] ?? w)
        .where((w) => !_ignoredNameWords.contains(w))
        .join(' ');
  }

  /// A set counts once the user ticked it. Data without a `_checked`
  /// field (older saves) is treated as done.
  static bool _isSetDone(Map<String, String> fields, int set) =>
      fields['set${set}_checked']?.trim().toLowerCase() != 'false';

  /// Number of done sets with at least one rep, from the per-set fields.
  static int completedSetCount(Map<String, String> fields) {
    var count = 0;
    for (var set = 1; set <= _maxSets; set++) {
      if (!_isSetDone(fields, set)) continue;
      final reps = int.tryParse(fields['set${set}_reps']?.trim() ?? '');
      if (reps != null && reps > 0) count++;
    }
    return count;
  }

  /// Done sets with at least one rep, as {reps, kg, rpe}. `rpe` is left
  /// out when the user didn't rate the set.
  static List<Map<String, dynamic>> completedSets(Map<String, String> fields) {
    final result = <Map<String, dynamic>>[];
    for (var set = 1; set <= _maxSets; set++) {
      if (!_isSetDone(fields, set)) continue;
      final reps = int.tryParse(fields['set${set}_reps']?.trim() ?? '');
      if (reps == null || reps <= 0) continue;
      final rpe = _parseDouble(fields['set${set}_rpe']);
      result.add({
        'reps': reps,
        'kg': _parseDouble(fields['set${set}_kg']) ?? 0.0,
        if (rpe != null && rpe >= 1 && rpe <= 10) 'rpe': rpe,
      });
    }
    return result;
  }

  /// Mean RPE over done sets the user actually rated (RPE 1–10), or null.
  static double? averageRpe(Map<String, String> fields) {
    var sum = 0.0;
    var count = 0;
    for (var set = 1; set <= _maxSets; set++) {
      if (!_isSetDone(fields, set)) continue;
      final reps = int.tryParse(fields['set${set}_reps']?.trim() ?? '');
      final rpe = _parseDouble(fields['set${set}_rpe']);
      if (reps == null || reps <= 0 || rpe == null || rpe < 1 || rpe > 10) {
        continue;
      }
      sum += rpe;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Reps + RIR, or null if the set is invalid.
  static double? _effectiveReps(double weight, int reps, double rpe) {
    if (weight <= 0 || reps <= 0 || rpe < 1 || rpe > 10) return null;
    final rir = (10 - rpe).clamp(0.0, _maxRir).toDouble();
    return reps + rir;
  }

  /// Brzycki — used for sets of up to 10 effective reps.
  static double _brzycki(double weight, double eff) =>
      eff <= 1 ? weight : weight * 36 / (37 - eff);

  /// O'Conner — only used when an exercise has no set of 10 effective
  /// reps or fewer, since Brzycki breaks down at high reps.
  static double _oConner(double weight, double eff) => weight * (1 + eff / 40);

  /// Best e1RM over the completed sets. Sets of <= 10 effective reps
  /// (Brzycki) take priority; high-rep sets (O'Conner) only count if the
  /// exercise has no low-rep set at all.
  static double? _bestOneRepMax(Map<String, String> fields) {
    double? bestLowRep;
    double? bestHighRep;
    for (var set = 1; set <= _maxSets; set++) {
      if (!_isSetDone(fields, set)) continue;
      final weight = _parseDouble(fields['set${set}_kg']);
      final reps = int.tryParse(fields['set${set}_reps'] ?? '');
      if (weight == null || reps == null) continue;
      // RPE 0 / blank means "not rated" in the workout screen.
      final rawRpe = _parseDouble(fields['set${set}_rpe']);
      final rpe = (rawRpe == null || rawRpe < 1) ? _defaultRpe : rawRpe;
      final eff = _effectiveReps(weight, reps, rpe);
      if (eff == null) continue;
      if (eff <= _maxEffectiveReps) {
        final e = _brzycki(weight, eff);
        if (bestLowRep == null || e > bestLowRep) bestLowRep = e;
      } else {
        final e = _oConner(weight, eff);
        if (bestHighRep == null || e > bestHighRep) bestHighRep = e;
      }
    }
    return bestLowRep ?? bestHighRep;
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
