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

  Future<Map<String, double>> record(
    Map<String, Map<String, String>> inputs,
  ) async {
    await DailyTrackingService.recordWorkout(
      planTitle: 'Plan',
      dayName: 'Day 1',
      durationSeconds: 60,
      inputs: inputs,
    );
    final day = DailyTrackingService.getWorkoutDays(days: 1).single;
    return day['oneRepMaxes'] as Map<String, double>;
  }

  Map<String, String> doneSet(String kg, String reps, {String rpe = '0'}) => {
    'set1_kg': kg,
    'set1_reps': reps,
    'set1_rpe': rpe,
    'set1_checked': 'true',
  };

  test('matches library and AI names for the three lifts', () async {
    final maxes = await record({
      'Squats': doneSet('100', '1'),
      'Deadlifts': doneSet('140', '1'),
      'Barbell Bench Press 4×5': doneSet('80', '1'),
    });
    expect(maxes['squat'], 100);
    expect(maxes['deadlift'], 140);
    expect(maxes['bench'], 80);
  });

  test('ignores look-alike exercises', () async {
    final maxes = await record({
      'Front Squats': doneSet('100', '1'),
      'Hack Squats': doneSet('100', '1'),
      'Dumbbell Romanian Deadlift': doneSet('100', '1'),
      'Stiff-legged Deadlifts': doneSet('100', '1'),
      'Incline Bench Press - Barbell': doneSet('100', '1'),
      'Bench Press Narrow Grip': doneSet('100', '1'),
    });
    expect(maxes, isEmpty);
  });

  test('Romanian deadlifts count toward deadlift at 80%', () async {
    for (final name in [
      'Romanian Deadlift',
      'Barbell Romanian Deadlift (RDL)',
      'RDL',
    ]) {
      await Hive.box<Map>('daily_workouts').clear();
      final maxes = await record({name: doneSet('120', '1')});
      expect(maxes['deadlift'], closeTo(150, 0.001), reason: name);
    }
  });

  test('a real deadlift beats a weaker RDL estimate', () async {
    final maxes = await record({
      'Romanian Deadlift': doneSet('100', '1'), // → 125
      'Deadlifts': doneSet('140', '1'),
    });
    expect(maxes['deadlift'], 140);
  });

  test('only ticked sets count', () async {
    final maxes = await record({
      'Squats': {
        ...doneSet('100', '1'),
        'set2_kg': '200',
        'set2_reps': '1',
        'set2_rpe': '0',
        'set2_checked': 'false',
      },
      'Deadlifts': {
        'set1_kg': '180',
        'set1_reps': '1',
        'set1_rpe': '0',
        'set1_checked': 'false',
      },
    });
    expect(maxes['squat'], 100);
    expect(maxes.containsKey('deadlift'), isFalse);
  });

  test('unrated 8-rep set still produces an estimate', () async {
    final maxes = await record({'Bench Press': doneSet('100', '8')});
    // Brzycki at RPE 10: 100 * 36 / (37 - 8)
    expect(maxes['bench'], closeTo(100 * 36 / 29, 0.001));
  });

  test('high-rep sets use O\'Conner when no set is 10 reps or fewer', () async {
    final maxes = await record({'Squats': doneSet('100', '12')});
    expect(maxes['squat'], closeTo(100 * (1 + 12 / 40), 0.001));
  });

  test('high-rep sets are ignored when a low-rep set exists', () async {
    final maxes = await record({
      'Squats': {
        ...doneSet('60', '10'),
        // Would give 200 * 1.375 = 275 via O'Conner, but must be ignored.
        'set2_kg': '200',
        'set2_reps': '15',
        'set2_rpe': '0',
        'set2_checked': 'true',
      },
    });
    expect(maxes['squat'], closeTo(60 * 36 / 27, 0.001));
  });

  test('stores done sets with their RPE for the volume model', () async {
    await DailyTrackingService.recordWorkout(
      planTitle: 'Plan',
      dayName: 'Day 1',
      durationSeconds: 600,
      inputs: {
        'Bench Press': {
          'set1_kg': '80',
          'set1_reps': '8',
          'set1_rpe': '8',
          'set2_kg': '80',
          'set2_reps': '6',
          'set2_rpe': '0', // not rated
          'set3_kg': '80',
          'set3_reps': '5',
          'set3_checked': 'false',
        },
      },
    );
    final day = DailyTrackingService.getWorkoutDays(days: 1).single;
    final ex = (day['sessions'] as List).single['exercises'].single as Map;
    expect(ex['sets'], [
      {'reps': 8, 'kg': 80.0, 'rpe': 8.0},
      {'reps': 6, 'kg': 80.0},
    ]);
  });
}
