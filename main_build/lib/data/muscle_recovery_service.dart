import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/daily_tracking_service.dart';

/// Colour band a muscle falls into on the recovery silhouette.
enum RecoveryStatus {
  /// Never trained — grey.
  untrained,

  /// Below 30% — red.
  fatigued,

  /// 30% to 90% — yellow.
  recovering,

  /// 90% and above — green.
  recovered,
}

class MuscleRecoveryState {
  final MuscleGroup muscle;
  final DateTime lastTrainedAt;

  /// Weighted hard sets in the last session (primary = 1, secondary = 0.5).
  final double lastSessionSets;

  /// Mean rated RPE of those sets, or null if none were rated.
  final double? averageRpe;

  /// Hours until the base model reaches 90% (green).
  final double recoveryHours;

  /// Calculated recovery 0–100 from time, volume and intensity alone.
  final double baseRecovery;

  /// AI verdict in points (−20…+20), or 0 if there is none.
  final double aiAdjustment;
  final String? aiReason;

  /// Final 0–100 value the silhouette uses.
  final double recovery;

  const MuscleRecoveryState({
    required this.muscle,
    required this.lastTrainedAt,
    required this.lastSessionSets,
    required this.averageRpe,
    required this.recoveryHours,
    required this.baseRecovery,
    required this.aiAdjustment,
    required this.aiReason,
    required this.recovery,
  });

  RecoveryStatus get status => MuscleRecoveryService.statusFor(recovery);
}

/// Tracks per-muscle recovery.
///
/// Recovery = a calculated base (see [baseRecovery]) plus an optional,
/// bounded AI adjustment (see [setAiAdjustment]). The base alone is enough
/// for the silhouette to go red → yellow → green over time.
class MuscleRecoveryService {
  MuscleRecoveryService._();

  static const String _boxName = 'muscle_recovery';
  static const double recoveringThreshold = 30;
  static const double recoveredThreshold = 90;
  static const double maxAiAdjustment = 20;
  static const double _secondaryWeight = 0.5;

  // Hours for a typical session (~6 hard sets, RPE ~8) to reach 90%.
  static const double _smallHours = 48;
  static const double _mediumHours = 60;
  static const double _largeHours = 72;
  static const Map<MuscleGroup, double> _baseHours = {
    MuscleGroup.biceps: _smallHours,
    MuscleGroup.triceps: _smallHours,
    MuscleGroup.forearms: _smallHours,
    MuscleGroup.calves: _smallHours,
    MuscleGroup.abs: _smallHours,
    MuscleGroup.obliques: _smallHours,
    MuscleGroup.shoulders: _smallHours,
    MuscleGroup.traps: _smallHours,
    MuscleGroup.abductors: _smallHours,
    MuscleGroup.chest: _mediumHours,
    MuscleGroup.lats: _mediumHours,
    MuscleGroup.upperBack: _mediumHours,
    MuscleGroup.glutes: _mediumHours,
    MuscleGroup.adductors: _mediumHours,
    MuscleGroup.quads: _largeHours,
    MuscleGroup.hamstrings: _largeHours,
    MuscleGroup.lowerBack: _largeHours,
  };

  /// Bumped on every change (and when the simulated day moves) so the
  /// silhouette knows to recolour.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void> init() async {
    await Hive.openBox<Map>(_boxName);
  }

  static Box<Map> get _box => Hive.box<Map>(_boxName);

  /// Forgets every muscle's training state and today's check-in.
  static Future<void> clear() async {
    await _box.clear();
    changes.value++;
  }

  static RecoveryStatus statusFor(double recovery) {
    if (recovery >= recoveredThreshold) return RecoveryStatus.recovered;
    if (recovery >= recoveringThreshold) return RecoveryStatus.recovering;
    return RecoveryStatus.fatigued;
  }

  // ── Base model ─────────────────────────────────────────────────

  /// Hours to reach 90%: the muscle's base time, scaled by volume
  /// (6 weighted sets = ×1.0, 2 sets = ×0.8, 14+ sets = ×1.4) and by
  /// intensity (RPE 8 or unrated = ×1.0, RPE 10 = ×1.14, RPE 6 = ×0.86).
  static double recoveryHoursFor(
    MuscleGroup muscle, {
    required double sets,
    double? averageRpe,
  }) {
    final base = _baseHours[muscle] ?? _mediumHours;
    final volume = (0.7 + 0.05 * sets).clamp(0.75, 1.4);
    final intensity = averageRpe == null
        ? 1.0
        : (1 + (averageRpe - 8) * 0.07).clamp(0.85, 1.15);
    return base * volume * intensity;
  }

  /// Linear 0 → 90% over [recoveryHours], then 90 → 100% over another
  /// quarter of that time.
  static double baseRecovery({
    required double hoursSince,
    required double recoveryHours,
  }) {
    if (hoursSince <= 0) return 0;
    if (hoursSince < recoveryHours) {
      return recoveredThreshold * hoursSince / recoveryHours;
    }
    final tail = (hoursSince - recoveryHours) / (recoveryHours * 0.25);
    return (recoveredThreshold + 10 * tail).clamp(0, 100).toDouble();
  }

  /// Applies the AI adjustment, fading it out as the base nears 100% so a
  /// negative verdict can delay green but never block it.
  static double combine(double base, double aiAdjustment) {
    final adj = aiAdjustment.clamp(-maxAiAdjustment, maxAiAdjustment);
    return (base + adj * (1 - base / 100)).clamp(0, 100).toDouble();
  }

  // ── Reads ──────────────────────────────────────────────────────

  static MuscleRecoveryState? stateOf(MuscleGroup muscle, {DateTime? now}) {
    final raw = _box.get(muscle.name);
    if (raw == null) return null;
    final trainedAt = DateTime.tryParse(raw['lastTrainedAt']?.toString() ?? '');
    if (trainedAt == null) return null;

    final sets = (raw['lastSessionSets'] as num?)?.toDouble() ?? 0;
    final rpe = (raw['averageRpe'] as num?)?.toDouble();
    final hours =
        (raw['recoveryHours'] as num?)?.toDouble() ??
        recoveryHoursFor(muscle, sets: sets, averageRpe: rpe);
    final elapsed = (now ?? currentTime()).difference(trainedAt);
    final base = baseRecovery(
      hoursSince: elapsed.inMinutes / 60,
      recoveryHours: hours,
    );
    final adj = (raw['aiAdjustment'] as num?)?.toDouble() ?? 0;

    return MuscleRecoveryState(
      muscle: muscle,
      lastTrainedAt: trainedAt,
      lastSessionSets: sets,
      averageRpe: rpe,
      recoveryHours: hours,
      baseRecovery: base,
      aiAdjustment: adj,
      aiReason: raw['aiReason']?.toString(),
      recovery: combine(base, adj),
    );
  }

  static Map<MuscleGroup, MuscleRecoveryState> allStates({DateTime? now}) {
    final at = now ?? currentTime();
    return {
      for (final m in MuscleGroup.values)
        if (stateOf(m, now: at) case final state?) m: state,
    };
  }

  // ── Writes ─────────────────────────────────────────────────────

  /// Marks every muscle trained by a completed exercise as just trained.
  /// An exercise counts once at least one set is done. Clears any AI
  /// adjustment on those muscles. Returns the muscles that were updated.
  static Future<Set<MuscleGroup>> recordWorkout({
    required List<Map<String, dynamic>> exercises,
    required Map<String, Map<String, String>> inputs,
    DateTime? date,
  }) async {
    final sets = <MuscleGroup, double>{};
    final rpeSum = <MuscleGroup, double>{};
    final rpeWeight = <MuscleGroup, double>{};

    void add(MuscleGroup m, double weightedSets, double? rpe) {
      sets[m] = (sets[m] ?? 0) + weightedSets;
      if (rpe != null) {
        rpeSum[m] = (rpeSum[m] ?? 0) + rpe * weightedSets;
        rpeWeight[m] = (rpeWeight[m] ?? 0) + weightedSets;
      }
    }

    for (final exercise in exercises) {
      final name = (exercise['name']?.toString() ?? '').trim();
      final fields = inputs[name];
      if (fields == null) continue;
      final done = DailyTrackingService.completedSetCount(fields);
      if (done == 0) continue;
      final rpe = DailyTrackingService.averageRpe(fields);

      final muscles = ExerciseMuscleResolver.resolve(exercise);
      for (final m in muscles.primary) {
        add(m, done.toDouble(), rpe);
      }
      for (final m in muscles.secondary) {
        add(m, done * _secondaryWeight, rpe);
      }
    }
    if (sets.isEmpty) return {};

    final trainedAt = date ?? currentTime();
    for (final entry in sets.entries) {
      final m = entry.key;
      final weight = rpeWeight[m];
      final rpe = weight == null ? null : rpeSum[m]! / weight;
      await _box.put(m.name, {
        'lastTrainedAt': trainedAt.toIso8601String(),
        'lastSessionSets': entry.value,
        if (rpe != null) 'averageRpe': rpe,
        'recoveryHours': recoveryHoursFor(
          m,
          sets: entry.value,
          averageRpe: rpe,
        ),
      });
    }
    changes.value++;
    return sets.keys.toSet();
  }

  /// Stores the AI verdict for a trained muscle: [points] is clamped to
  /// ±[maxAiAdjustment] and kept until the muscle is trained again.
  static Future<void> setAiAdjustment(
    MuscleGroup muscle,
    double points, {
    String? reason,
  }) async {
    final raw = _box.get(muscle.name);
    if (raw == null) return;
    await _box.put(muscle.name, {
      ...Map<String, dynamic>.from(raw),
      'aiAdjustment': points.clamp(-maxAiAdjustment, maxAiAdjustment),
      if (reason != null) 'aiReason': reason,
    });
    changes.value++;
  }

  /// Call when the simulated day changes so the silhouette recomputes.
  static void notifyClockChanged() => changes.value++;

  // Stored in the same box under a key no muscle uses.
  static const String _checkInKey = '__check_in__';

  /// True if the user already did the recovery check-in on the current
  /// tracking day.
  static bool get checkedInToday {
    final raw = _box.get(_checkInKey);
    final date = DateTime.tryParse(raw?['date']?.toString() ?? '');
    if (date == null) return false;
    final today = DailyTrackingService.trackingDate;
    return date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
  }

  static Future<void> markCheckedIn() async {
    await _box.put(_checkInKey, {
      'date': DailyTrackingService.trackingDate.toIso8601String(),
    });
    changes.value++;
  }

  /// The app's tracking date (respects the day simulator) with the
  /// current time of day.
  static DateTime currentTime() {
    final day = DailyTrackingService.trackingDate;
    final now = DateTime.now();
    return DateTime(
      day.year,
      day.month,
      day.day,
      now.hour,
      now.minute,
      now.second,
    );
  }
}
