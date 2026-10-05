import 'package:hive_flutter/hive_flutter.dart';

class DailyTrackingService {
  static const String _calorieBoxName = 'daily_calories';
  static const String _workoutBoxName = 'daily_workouts';
  static const String _metaBoxName = 'daily_tracking_meta';
  static const String _dayOffsetKey = 'day_offset';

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
  }

  /// Returns the app's current tracking date. The offset is used by the
  /// in-app day simulator so date-based features can be tested without
  /// changing the device clock.
  static DateTime get trackingDate {
    final meta = Hive.box<String>(_metaBoxName);
    final offset = int.tryParse(meta.get(_dayOffsetKey) ?? '0') ?? 0;
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day);
    return date.add(Duration(days: offset));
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
    await Hive.box<dynamic>(_calorieBoxName).put(today, 0.0);
    await metadata.put('last_date', today);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime _dateFromKey(String key) {
    final parts = key.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  static Future<double> addCalories({
    required double calories,
    DateTime? date,
  }) async {
    await _rolloverIfNeeded();
    final key = _dateKey(date ?? trackingDate);
    final box = Hive.box<dynamic>(_calorieBoxName);
    final updated =
        (box.get(key, defaultValue: 0.0) as num).toDouble() + calories;
    await box.put(key, updated);
    return updated;
  }

  static double getCaloriesForDate(DateTime date) {
    final value = Hive.box<dynamic>(_calorieBoxName).get(_dateKey(date));
    return value is num ? value.toDouble() : 0.0;
  }

  static double getTodayCalories() {
    final meta = Hive.box<String>(_metaBoxName);
    final today = _dateKey(trackingDate);
    if (meta.get('last_date') != today) {
      Hive.box<dynamic>(_calorieBoxName).put(today, 0.0);
      meta.put('last_date', today);
    }
    return getCaloriesForDate(trackingDate);
  }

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
    var totalVolume = 0.0;
    double? benchOneRepMax;

    for (final entry in inputs.entries) {
      if (entry.key.trim().toLowerCase() == 'bench press') {
        final setResult = _calculateBenchOneRepMax(entry.value);
        if (setResult != null &&
            (benchOneRepMax == null || setResult > benchOneRepMax)) {
          benchOneRepMax = setResult;
        }
      }
      final reps = _firstNumber(entry.value['reps'] ?? '');
      final kg = _firstDouble(entry.value['kg'] ?? '');
      final volume = reps * kg;
      totalVolume += volume;
      exercises.add({
        'name': entry.key,
        'reps': reps,
        'kg': kg,
        'volume': volume,
      });
    }

    final box = Hive.box<Map>(_workoutBoxName);
    final current = Map<String, dynamic>.from(box.get(key) ?? {});
    final sessions = (current['sessions'] is List)
        ? List<Map<String, dynamic>>.from(
            (current['sessions'] as List).whereType<Map>().map(
              (session) => Map<String, dynamic>.from(session),
            ),
          )
        : <Map<String, dynamic>>[];
    sessions.add({
      'planTitle': planTitle,
      'dayName': dayName,
      'durationSeconds': durationSeconds,
      'totalVolume': totalVolume,
      'exercises': exercises,
    });
    final updatedDay = <String, dynamic>{'date': key, 'sessions': sessions};
    final existingBench = (current['benchOneRepMax'] as num?)?.toDouble();
    if (benchOneRepMax != null &&
        (existingBench == null || benchOneRepMax > existingBench)) {
      updatedDay['benchOneRepMax'] = benchOneRepMax;
    } else if (existingBench != null) {
      updatedDay['benchOneRepMax'] = existingBench;
    }
    await box.put(key, updatedDay);
  }

  static List<Map<String, dynamic>> getWorkoutDays({required int days}) {
    final cutoff = trackingDate.subtract(Duration(days: days - 1));
    final box = Hive.box<Map>(_workoutBoxName);
    final result = <Map<String, dynamic>>[];
    for (final entry in box.toMap().entries) {
      final key = entry.key.toString();
      final date = _dateFromKey(key);
      if (date.isBefore(DateTime(cutoff.year, cutoff.month, cutoff.day))) {
        continue;
      }
      final value = Map<String, dynamic>.from(entry.value);
      result.add({
        'date': date,
        'sessions': value['sessions'],
        'benchOneRepMax': value['benchOneRepMax'], // ← add this
      });
    }
    result.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );
    return result;
  }

  static int _firstNumber(String value) =>
      int.tryParse(RegExp(r'\d+').firstMatch(value)?.group(0) ?? '') ?? 0;

  static double _firstDouble(String value) {
    final normalized = value.replaceAll(',', '.');
    return double.tryParse(
          RegExp(r'\d+(?:\.\d+)?').firstMatch(normalized)?.group(0) ?? '',
        ) ??
        0.0;
  }

  static double? _calculateBenchOneRepMax(Map<String, String> fields) {
    double? highestWeight;
    var highestReps = 0;
    var highestRpe = 1;

    for (var set = 1; set <= 50; set++) {
      final weight = _parseDouble(fields['set${set}_kg']);
      if (weight == null) continue;
      final reps = int.tryParse(fields['set${set}_reps'] ?? '');
      final rpe = int.tryParse(fields['set${set}_rpe'] ?? '');
      if (reps == null || rpe == null || rpe < 1 || rpe > 10) continue;
      if (highestWeight == null || weight > highestWeight) {
        highestWeight = weight;
        highestReps = reps;
        highestRpe = rpe;
      }
    }

    if (highestWeight == null || highestWeight <= 0 || highestReps <= 0) {
      return null;
    }

    final adjustedReps = highestReps + (10 - highestRpe);
    if (adjustedReps <= 5) {
      final denominator = 37 - adjustedReps;
      return highestWeight * (36 / denominator);
    }
    return highestWeight * (1 + adjustedReps / 30);
  }

  static double? _parseDouble(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return double.tryParse(value.replaceAll(',', '.'));
  }
}
