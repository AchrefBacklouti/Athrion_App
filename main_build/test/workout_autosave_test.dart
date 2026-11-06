import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/workout/play_plan_page.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/workout_plans.dart';
import 'package:main_build/data/workout_progress_service.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('autosave-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await MuscleRecoveryService.init();
    await WorkoutProgressService.init();
  });

  // Hive is closed at the end of each test body (see closeHive) — closing
  // it here, after the fake clock stops, would wait forever.
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  const plan = WorkoutPlan(
    title: 'Pull Day',
    duration: '45 min',
    exercises: '1 exercise',
    dayNames: ['Day 1'],
    dayExercises: [
      [
        {'name': 'Romanian Deadlift', 'sets': '1', 'reps': '1'},
      ],
    ],
  );

  Future<void> settle(WidgetTester tester) async {
    // The session timer ticks every second, so pumpAndSettle never settles.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Hive writes are real I/O, but the code awaiting them runs in the test's
  // fake-async zone, so alternate real waits and pumps until [done].
  Future<void> flushUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 30 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
    expect(done(), isTrue, reason: 'background work did not finish');
  }

  Future<void> closeHive(WidgetTester tester) async {
    // Drop the widget tree first so the session timer stops.
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    Hive.close().then((_) => closed = true);
    await flushUntil(tester, () => closed);
  }

  Future<void> openWorkout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const PlayPlanPage(plan: plan),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Start Training Mode'));
    await settle(tester);
  }

  Future<void> enterTickedSet(WidgetTester tester, String kg) async {
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('kg-0-0')),
        matching: find.byType(TextField),
      ),
      kg,
    );
    final setRow = find.ancestor(
      of: find.text('Set 1'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find
          .descendant(of: setRow.first, matching: find.byType(GestureDetector))
          .first,
    );
    await settle(tester);
  }

  testWidgets('finishing a workout saves and records it without asking', (
    tester,
  ) async {
    await openWorkout(tester);
    await enterTickedSet(tester, '120');
    final recoveryVersion = MuscleRecoveryService.changes.value;

    await tester.tap(find.text('Done'));
    await settle(tester);
    // Summary sheet → Continue. No save dialog follows.
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Yes, Save'), findsNothing);

    // Muscle recovery is written last and bumps `changes` only after every
    // muscle is stored — wait for that so no write is left in flight.
    await flushUntil(
      tester,
      () => MuscleRecoveryService.changes.value > recoveryVersion,
    );
    expect(
      find.text('Workout saved. Your stats are updating.'),
      findsOneWidget,
    );

    // Deadlift graph data: RDL 120 × 1 → 150 kg deadlift estimate.
    final day = DailyTrackingService.getWorkoutDays(days: 1).single;
    expect((day['oneRepMaxes'] as Map)['deadlift'], closeTo(150, 0.001));
    // Muscle map updated.
    expect(
      MuscleRecoveryService.stateOf(MuscleGroup.hamstrings)?.status,
      RecoveryStatus.fatigued,
    );
    // Reps/kg kept for next time.
    expect(
      WorkoutProgressService.getPlanProgress(
        WorkoutProgressService.planKey(
          title: plan.title,
          duration: plan.duration,
          daysCount: 1,
        ),
      )[0]?['Romanian Deadlift']?['set1_kg'],
      '120',
    );
    await closeHive(tester);
  });

  testWidgets('leaving early keeps progress but records nothing', (
    tester,
  ) async {
    await openWorkout(tester);
    await enterTickedSet(tester, '100');

    await tester.tap(find.byIcon(Icons.close));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);

    await flushUntil(
      tester,
      () => find
          .text('Progress saved. Pick up where you left off anytime.')
          .evaluate()
          .isNotEmpty,
    );
    expect(find.text('Continue Training'), findsOneWidget);
    expect(DailyTrackingService.getWorkoutDays(days: 1), isEmpty);
    expect(MuscleRecoveryService.allStates(), isEmpty);
    await closeHive(tester);
  });

  testWidgets('with no sets ticked, offers to count them all', (tester) async {
    await openWorkout(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('kg-0-0')),
        matching: find.byType(TextField),
      ),
      '100',
    );
    await settle(tester);

    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('No sets ticked'), findsOneWidget);
    await tester.tap(find.text('Count all sets'));
    await settle(tester);
    await tester.tap(find.text('Continue'));
    await settle(tester);

    await flushUntil(
      tester,
      () => DailyTrackingService.getWorkoutDays(days: 1).isNotEmpty,
    );
    final day = DailyTrackingService.getWorkoutDays(days: 1).single;
    // RDL 100 × 1 → 125 kg deadlift estimate, so the set was counted.
    expect((day['oneRepMaxes'] as Map)['deadlift'], closeTo(125, 0.001));
    await closeHive(tester);
  });
}
