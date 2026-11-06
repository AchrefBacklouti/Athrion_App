import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/stats/trend_detail_page.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/mock_data_service.dart';
import 'package:main_build/data/muscle_balance.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/progress_stats.dart';
import 'package:main_build/data/training_stimulus.dart';
import 'package:main_build/data/weight_log_service.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('weight-mock-');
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

  DateTime today() {
    final t = DailyTrackingService.trackingDate;
    return DateTime(t.year, t.month, t.day);
  }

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

    test(
      'sample weigh-ins fill in only days the user has not logged',
      () async {
        await WeightLogService.putMock([
          WeightEntry(today().subtract(const Duration(days: 2)), 81),
          WeightEntry(today().subtract(const Duration(days: 1)), 80.8),
        ]);
        await WeightLogService.log(
          78,
          today().subtract(const Duration(days: 1)),
        );
        expect(WeightLogService.history().map((e) => e.weight), [81, 78]);
        expect(
          WeightLogService.entryOn(today().subtract(const Duration(days: 2))),
          isNull,
        );

        await WeightLogService.removeMock();
        expect(WeightLogService.history().map((e) => e.weight), [78]);
      },
    );
  });

  group('MockDataService', () {
    test('fills every graph and the overview, then removes cleanly', () async {
      Future<void> recordMine(DateTime date) =>
          DailyTrackingService.recordWorkout(
            planTitle: 'Mine',
            dayName: 'Day 1',
            durationSeconds: 60,
            date: date,
            inputs: {
              'Bench Press': {
                'set1_kg': '60',
                'set1_reps': '5',
                'set1_rpe': '8',
                'set1_checked': 'true',
              },
            },
          );

      // Entered by hand before the samples existed: removed on first sync.
      final oldDay = today().subtract(const Duration(days: 9));
      await recordMine(oldDay);
      await WeightLogService.log(95, oldDay);
      await BodyMeasurementService.save(
        date: oldDay,
        readings: {
          MeasureSite.waist: [90],
        },
      );

      await MockDataService.sync();

      bool isMine(Map<String, dynamic> d) =>
          (d['sessions'] as List).any((s) => s['planTitle'] == 'Mine');
      expect(DailyTrackingService.getAllWorkoutDays().where(isMine), isEmpty);
      expect(WeightLogService.entryOn(oldDay), isNull);
      expect(
        WeightLogService.history().map((e) => e.weight),
        isNot(contains(95)),
      );
      expect(BodyMeasurementService.hasReal, isFalse);

      // Strength graph, recent progress and balance views have data.
      expect(
        DailyTrackingService.getWorkoutDays(days: 84).length,
        greaterThan(20),
      );
      expect(
        liftProgress().map((p) => p.label),
        containsAll(['Bench press', 'Squat', 'Deadlift']),
      );
      expect(strengthChangePercent(), isNotNull);
      expect(currentMuscleBalance().hasEnoughData, isTrue);
      expect(currentTrainingVolume().hasData, isTrue);
      expect(WeightLogService.history(days: 30).length, greaterThan(5));
      expect(BodyMeasurementService.history().length, greaterThanOrEqualTo(13));
      expect(
        asymmetryFlags(BodyMeasurementService.history()).first.persistent,
        isTrue,
      );

      // Logged after that: kept, and running again duplicates nothing.
      await recordMine(today());
      await WeightLogService.log(78.2, today());
      final count = DailyTrackingService.getAllWorkoutDays().length;
      await MockDataService.sync();
      expect(DailyTrackingService.getAllWorkoutDays().length, count);
      expect(WeightLogService.entryOn(today()), 78.2);

      await MockDataService.removeAll();
      final left = DailyTrackingService.getAllWorkoutDays();
      expect(left.single['date'], today());
      expect(WeightLogService.history().single.weight, 78.2);
      expect(BodyMeasurementService.history(), isEmpty);
    });
  });

  test('a year of sample data looks like real progress', () async {
    await MockDataService.sync();
    final year = DailyTrackingService.getWorkoutDays(days: 365);
    double avg(Iterable<TrendDataPoint> p) =>
        p.map((e) => e.value).reduce((a, b) => a + b) / p.length;

    // Every scope has points, 1M included.
    final month = DailyTrackingService.getWorkoutDays(days: 30);
    expect(liftSeries(month, 'bench').length, greaterThanOrEqualTo(3));
    expect(WeightLogService.history(days: 30).length, greaterThan(10));

    // Each lift climbs over the year.
    for (final lift in ['bench', 'squat', 'deadlift']) {
      final s = liftSeries(year, lift);
      final start = avg(s.take(4));
      final end = avg(s.skip(s.length - 4));
      printOnFailure('$lift: ${s.length} pts, $start → $end');
      expect(end / start, inInclusiveRange(1.08, 1.30), reason: lift);
    }

    // The total moves steadily: few sharp drops (deloads, the missed week).
    final (total, isVolume) = overallStrengthSeries(year);
    expect(isVolume, isFalse);
    var drops = 0;
    for (var i = 1; i < total.length; i++) {
      if (total[i].value < total[i - 1].value * 0.96) drops++;
    }
    printOnFailure('total: ${total.length} pts, $drops sharp drops');
    expect(drops / total.length, lessThan(0.1));

    // Bodyweight: lean bulk, then a cut. The trend peaks in between.
    final weights = WeightLogService.history(days: 365);
    final trend = emaTrend([for (final w in weights) w.weight]);
    final peak = trend.indexOf(trend.reduce((a, b) => a > b ? a : b));
    expect(peak / trend.length, inInclusiveRange(0.5, 0.8));
    expect(trend.first, lessThan(trend[peak] - 2.5));
    expect(trend.last, lessThan(trend[peak] - 1.5));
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
