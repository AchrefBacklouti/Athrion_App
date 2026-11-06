import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

enum StepTrackingStatus {
  /// Waiting for permission or the first sensor reading.
  starting,
  tracking,

  /// The user refused physical-activity access.
  denied,

  /// The device has no step sensor (or it failed).
  unavailable,
}

/// Bookkeeping for turning the sensor's "steps since boot" into "steps
/// today". Stored after every reading.
@immutable
class StepCounterState {
  /// Day the count belongs to, as yyyy-mm-dd.
  final String day;

  /// Sensor value that counts as 0 steps today.
  final int baseline;

  /// Steps counted today before a reboot reset the sensor.
  final int offset;

  /// Last sensor value seen, to spot reboots and bridge midnight.
  final int lastRaw;

  const StepCounterState({
    required this.day,
    required this.baseline,
    required this.offset,
    required this.lastRaw,
  });

  int get steps => offset + lastRaw - baseline;

  Map<String, dynamic> toJson() => {
    'day': day,
    'baseline': baseline,
    'offset': offset,
    'lastRaw': lastRaw,
  };

  static StepCounterState? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final day = raw['day'];
    final baseline = raw['baseline'];
    final offset = raw['offset'];
    final lastRaw = raw['lastRaw'];
    if (day is! String || baseline is! int || offset is! int) return null;
    if (lastRaw is! int) return null;
    return StepCounterState(
      day: day,
      baseline: baseline,
      offset: offset,
      lastRaw: lastRaw,
    );
  }

  /// Applies a sensor reading [raw] (steps since boot) taken on [today].
  ///
  /// - First reading ever: start counting from now.
  /// - New day: steps walked since the last reading (e.g. overnight, app
  ///   closed) go to today, since the sensor can't say when they happened.
  /// - Sensor went backwards: the phone rebooted, so keep today's count
  ///   in [offset] and count again from 0.
  static StepCounterState next(
    StepCounterState? previous,
    int raw, {
    required String today,
  }) {
    if (previous == null) {
      return StepCounterState(
        day: today,
        baseline: raw,
        offset: 0,
        lastRaw: raw,
      );
    }
    final rebooted = raw < previous.lastRaw;
    if (previous.day != today) {
      return StepCounterState(
        day: today,
        baseline: rebooted ? 0 : previous.lastRaw,
        offset: 0,
        lastRaw: raw,
      );
    }
    if (rebooted) {
      return StepCounterState(
        day: today,
        baseline: 0,
        offset: previous.steps,
        lastRaw: raw,
      );
    }
    return StepCounterState(
      day: today,
      baseline: previous.baseline,
      offset: previous.offset,
      lastRaw: raw,
    );
  }
}

/// Counts today's steps from the phone's step sensor while the app runs.
/// The sensor keeps counting when the app is closed, so the next reading
/// catches up on everything walked in between.
///
/// Box `step_counter`: 'state' → [StepCounterState], and one
/// 'yyyy-mm-dd' → steps entry per day for history.
class StepCounterService {
  StepCounterService._();

  static const String _boxName = 'step_counter';
  static const String _stateKey = 'state';
  static const int dailyGoal = 10000;

  /// Today's steps, or null before the first reading of the day.
  static final ValueNotifier<int?> todaySteps = ValueNotifier<int?>(null);
  static final ValueNotifier<StepTrackingStatus> status =
      ValueNotifier<StepTrackingStatus>(StepTrackingStatus.starting);

  static StreamSubscription<StepCount>? _sub;
  static Timer? _dayTimer;

  static Box get _box => Hive.box(_boxName);

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static Future<void> init() async {
    await Hive.openBox(_boxName);
    _showStoredToday();
    // Midnight with the app open and no new steps: show 0 for the new day.
    _dayTimer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => _showStoredToday(),
    );
    unawaited(start());
  }

  /// Asks for permission if needed and starts listening. Safe to call
  /// again, e.g. from a "try again" button after a denial.
  static Future<void> start() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      status.value = StepTrackingStatus.unavailable;
      return;
    }
    // iOS asks for Motion & Fitness access by itself on first use.
    if (Platform.isAndroid) {
      final result = await Permission.activityRecognition.request();
      if (!result.isGranted) {
        status.value = StepTrackingStatus.denied;
        return;
      }
    }
    await _sub?.cancel();
    _sub = Pedometer.stepCountStream.listen(
      (event) => _onReading(event.steps),
      onError: (Object e) {
        debugPrint('StepCounterService: $e');
        status.value = StepTrackingStatus.unavailable;
      },
      cancelOnError: true,
    );
  }

  static Future<void> openSettings() => openAppSettings();

  /// Stored steps for any day (null if nothing was recorded).
  static int? stepsOn(DateTime date) {
    final value = _box.get(dayKey(date));
    return value is int ? value : null;
  }

  static Future<void> _onReading(int raw) async {
    final today = dayKey(DateTime.now());
    final state = StepCounterState.next(
      StepCounterState.fromJson(_box.get(_stateKey)),
      raw,
      today: today,
    );
    await _box.put(_stateKey, state.toJson());
    await _box.put(today, state.steps);
    todaySteps.value = state.steps;
    status.value = StepTrackingStatus.tracking;
  }

  static void _showStoredToday() {
    final today = DateTime.now();
    final stored = stepsOn(today);
    if (stored != null) {
      todaySteps.value = stored;
    } else if (todaySteps.value != null) {
      // Day rolled over before the next reading.
      todaySteps.value = 0;
    }
  }
}
