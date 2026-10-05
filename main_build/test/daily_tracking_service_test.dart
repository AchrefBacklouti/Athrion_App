import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/daily_tracking_service.dart';

void main() {
  late Directory hiveDirectory;

  setUp(() async {
    hiveDirectory = await Directory.systemTemp.createTemp('daily-tracking-');
    Hive.init(hiveDirectory.path);
    await DailyTrackingService.init();
  });

  tearDown(() async {
    await Hive.close();
    await hiveDirectory.delete(recursive: true);
  });

  test('records deadlift e1RM and keeps legacy bench maxes', () async {
    final today = DailyTrackingService.trackingDate;
    final dateKey =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    await Hive.box<Map>('daily_workouts').put(dateKey, {
      'date': dateKey,
      'sessions': <Map<String, dynamic>>[],
      'benchOneRepMax': 150.0,
    });

    await DailyTrackingService.recordWorkout(
      planTitle: 'Strength',
      dayName: 'Day 1',
      durationSeconds: 1800,
      inputs: {
        'Conventional Deadlift': {
          'set1_kg': '100',
          'set1_reps': '5',
          'set1_rpe': '10',
        },
        'Bench Press': {'set1_kg': '100', 'set1_reps': '2', 'set1_rpe': '10'},
      },
    );

    final day = DailyTrackingService.getWorkoutDays(days: 1).single;
    final maxes = day['oneRepMaxes'] as Map<String, double>;
    expect(maxes['deadlift'], closeTo(112.5, 0.001));
    expect(maxes['bench'], 150);
  });
}
