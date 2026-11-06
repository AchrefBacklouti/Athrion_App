import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/stats/trend_detail_page.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/sample_data_cleanup.dart';
import 'package:main_build/data/weight_log_service.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('weight-log-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await MuscleRecoveryService.init();
    await BodyMeasurementService.init();
    await WeightLogService.init();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  DateTime today() => DailyTrackingService.trackingDate;
  String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> recordBench(DateTime date, String kg) =>
      DailyTrackingService.recordWorkout(
        planTitle: 'Mine',
        dayName: 'Day 1',
        durationSeconds: 60,
        date: date,
        inputs: {
          'Bench Press': {
            'set1_kg': kg,
            'set1_reps': '5',
            'set1_rpe': '8',
            'set1_checked': 'true',
          },
        },
      );

  group('WeightLogService', () {
    test('one entry per day; logging a day again replaces it', () async {
      final d = today().subtract(const Duration(days: 3));
      await WeightLogService.log(80, d);
      await WeightLogService.log(79.4, d);
      await WeightLogService.log(79, today());
      final h = WeightLogService.history();
      expect(h.map((e) => e.weight), [79.4, 79]);
      expect(WeightLogService.entryOn(d), 79.4);
    });

    test('days filters by date, not by number of entries', () async {
      await WeightLogService.log(
        82,
        today().subtract(const Duration(days: 40)),
      );
      await WeightLogService.log(80, today().subtract(const Duration(days: 5)));
      expect(WeightLogService.history(days: 30).map((e) => e.weight), [80]);
      expect(WeightLogService.history(days: 90), hasLength(2));
    });
  });

  group('SampleDataCleanup', () {
    test('removes only the tagged sample data left by old builds', () async {
      final realDay = today().subtract(const Duration(days: 4));
      final mixedDay = today().subtract(const Duration(days: 3));
      final sampleDay = today().subtract(const Duration(days: 2));
      final sampleAt = sampleDay.add(const Duration(hours: 18));

      // Real workouts.
      await recordBench(realDay, '80');
      await recordBench(mixedDay, '60');

      // Sample sessions as old builds stored them.
      Map<String, dynamic> sampleSession(DateTime at) => {
        'planTitle': 'Sample PPL',
        'mock': true,
        'completedAt': at.toIso8601String(),
        'exercises': [
          {'name': 'Bench Press', 'e1rm': 200.0},
        ],
      };
      final workouts = Hive.box<Map>('daily_workouts');
      await workouts.put(key(sampleDay), {
        'date': key(sampleDay),
        'sessions': [sampleSession(sampleAt)],
        'oneRepMaxes': {'bench': 200.0},
      });
      final mixed = Map<String, dynamic>.from(workouts.get(key(mixedDay))!);
      await workouts.put(key(mixedDay), {
        ...mixed,
        'sessions': [
          ...(mixed['sessions'] as List),
          sampleSession(mixedDay.add(const Duration(hours: 20))),
        ],
        'oneRepMaxes': {'bench': 200.0},
      });

      // Recovery set by a sample session, and one set by a real one.
      final recovery = Hive.box<Map>('muscle_recovery');
      await recovery.put('chest', {
        'lastTrainedAt': sampleAt.toIso8601String(),
        'lastSessionSets': 4.0,
      });
      await recovery.put('quads', {
        'lastTrainedAt': realDay.toIso8601String(),
        'lastSessionSets': 4.0,
      });

      // Sample weigh-ins and measurements, plus real ones.
      await Hive.box('weight_history').put('__mock__', [
        {'recorded_at': sampleDay.toIso8601String(), 'weight': 77.0},
      ]);
      await WeightLogService.log(82.5, realDay);
      await Hive.box<Map>('body_measurements').put(key(sampleDay), {
        'date': sampleDay.toIso8601String(),
        'sites': {
          'waist': [80.0],
        },
        'mock': true,
      });
      await BodyMeasurementService.save(
        date: realDay,
        readings: {
          MeasureSite.waist: [90],
        },
      );
      await Hive.openBox('mock_data_meta');

      expect(await SampleDataCleanup.run(), isTrue);

      final days = DailyTrackingService.getAllWorkoutDays();
      expect(days.map((d) => d['date']), [realDay, mixedDay]);
      final mixedNow = days.last;
      expect((mixedNow['sessions'] as List).single['planTitle'], 'Mine');
      // 1RMs rebuilt from the real session only (60 × 5 @ RPE 8 = 72).
      expect((mixedNow['oneRepMaxes'] as Map)['bench'], closeTo(72, 0.001));

      expect(MuscleRecoveryService.stateOf(MuscleGroup.chest), isNull);
      expect(MuscleRecoveryService.stateOf(MuscleGroup.quads), isNotNull);
      expect(WeightLogService.history().map((e) => e.weight), [82.5]);
      expect(BodyMeasurementService.history().single.date, realDay);
      expect(await Hive.boxExists('mock_data_meta'), isFalse);

      // Nothing left to do the second time.
      expect(await SampleDataCleanup.run(), isFalse);
      expect(DailyTrackingService.getAllWorkoutDays(), hasLength(2));
    });
  });

  test('revokeUnearned drops unlocks the history no longer earns', () async {
    await ChallengeClaimService.init();
    await recordBench(today(), '80');
    await AchievementService.init();
    expect(AchievementService.unlockedIds, contains('first_workout'));

    // An unlock that only the deleted sample history had earned.
    await Hive.box<Map>(
      'achievements',
    ).put('workouts_100', {'unlockedAt': '2026-01-01', 'seen': true});
    await AchievementService.revokeUnearned();

    expect(AchievementService.unlockedIds, contains('first_workout'));
    expect(AchievementService.unlockedIds, isNot(contains('workouts_100')));
  });

  group('trend page', () {
    Future<void> open(WidgetTester tester, String title) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: TrendDetailPage(
            title: title,
            unit: 'kg',
            accentColor: const Color(0xFFFF9800),
            icon: Icons.monitor_weight,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a single workout shows on the strength graph', (tester) async {
      await tester.runAsync(
        () => DailyTrackingService.recordWorkout(
          planTitle: 'P',
          dayName: 'D',
          durationSeconds: 60,
          inputs: {
            'Squat': {
              'set1_kg': '100',
              'set1_reps': '5',
              'set1_rpe': '8',
              'set1_checked': 'true',
            },
          },
        ),
      );
      await open(tester, 'Strength');
      expect(find.textContaining('No workouts'), findsNothing);
      // Squat 100 × 5 at RPE 8 → 120 kg estimated 1RM; Overall is the total.
      expect(find.text('120.0 kg'), findsWidgets);
      expect(find.textContaining('Est. 1RM total'), findsOneWidget);
    });

    testWidgets('Log weight saves for an earlier day and updates the graph', (
      tester,
    ) async {
      await open(tester, 'Bodyweight');
      expect(find.textContaining('No weigh-ins'), findsOneWidget);

      await tester.tap(find.text('Log weight'));
      await tester.pumpAndSettle();
      expect(find.text('Log your weight'), findsOneWidget);
      await tester.tap(find.text('Yesterday'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '77.5');
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text('Log your weight'), findsNothing);
      expect(find.textContaining('No weigh-ins'), findsNothing);
      expect(
        WeightLogService.entryOn(today().subtract(const Duration(days: 1))),
        77.5,
      );
    });

    testWidgets('rejects an impossible weight', (tester) async {
      await open(tester, 'Bodyweight');
      await tester.tap(find.text('Log weight'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter a weight between'), findsOneWidget);
    });
  });
}
