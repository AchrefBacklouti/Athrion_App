import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/workout/widgets/plan_cover.dart';
import 'package:main_build/Views/main_app/workout/workout_page_content.dart';
import 'package:main_build/data/exercise_cache_service.dart';
import 'package:main_build/data/local_plan_service.dart';
import 'package:main_build/data/workout_plans.dart';

void main() {
  test('every built-in plan has a cover that exists', () {
    for (final plan in kSuggestedPlans) {
      final asset = plan.imageAsset;
      expect(asset, isNotNull, reason: plan.title);
      expect(
        File(asset!).existsSync(),
        isTrue,
        reason: '${plan.title}: $asset',
      );
      // Bundled through the `assets/img/plans/` folder entry in pubspec.
      expect(asset, startsWith('assets/img/plans/'));
    }
  });

  test('plans saved with a removed image get the new cover', () {
    // A saved copy of a built-in plan gets that plan's own cover, even
    // when two plans used to share an image.
    WorkoutPlan saved(String title, String asset) => WorkoutPlan.fromJson({
      'title': title,
      'duration': '',
      'exercises': '',
      'imageAsset': asset,
    });
    expect(
      saved('Arnold Split', 'assets/img/plans/dumbells.jpg').imageAsset,
      'assets/img/plans/arnold_split.png',
    );
    expect(
      saved('Starting Strength', 'assets/img/plans/dumbells.jpg').imageAsset,
      'assets/img/plans/starting_strength.png',
    );
    // Renamed or cloud plans fall back to the matching replacement.
    final renamed = saved('My PPL', 'assets/img/plans/gsb.png');
    expect(renamed.imageAsset, 'assets/img/plans/push_pull_legs.png');
    expect(File(renamed.imageAsset!).existsSync(), isTrue);
    // Current images and the user's own photos are left alone.
    expect(
      saved('X', 'assets/img/plans/hiit.png').imageAsset,
      'assets/img/plans/hiit.png',
    );
    expect(
      renamed.copyWith(title: 'Renamed again').imageAsset,
      'assets/img/plans/push_pull_legs.png',
    );
  });

  testWidgets('the covers load from the app bundle, not the placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Wrap(
          children: [
            for (final plan in kSuggestedPlans)
              SizedBox(width: 60, height: 60, child: PlanCover(plan: plan)),
          ],
        ),
      ),
    );
    final context = tester.element(find.byType(Wrap));
    await tester.runAsync(() async {
      for (final plan in kSuggestedPlans) {
        await precacheImage(AssetImage(plan.imageAsset!), context);
      }
    });
    await tester.pumpAndSettle();
    expect(find.byType(PlanCoverPlaceholder), findsNothing);
    expect(find.byType(Image), findsNWidgets(kSuggestedPlans.length));
  });

  group('Workout tab', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('workout-tab-');
      Hive.init(dir.path);
      await LocalPlanService.init();
      await ExerciseCacheService.init();
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    testWidgets('offline, saved plans and the built-in library still show', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      // A plan saved before the cover refresh, with its old image.
      await tester.runAsync(
        () => Hive.box<Map>('custom_plans').add({
          'title': 'Push / Pull / Legs',
          'duration': '75 min',
          'exercises': '18 exercises',
          'imageAsset': 'assets/img/plans/gsb.png',
        }),
      );

      // Supabase isn't set up in tests, so the cloud library call fails.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: WorkoutPageContent()),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.textContaining('Unable to load'), findsNothing);
      expect(find.text('Couch to 5K'), findsOneWidget);

      await tester.tap(find.text('Custom'));
      await tester.pump();
      expect(find.text('Push / Pull / Legs'), findsOneWidget);
      final cover = tester.widget<PlanCover>(find.byType(PlanCover).first);
      expect(cover.plan.imageAsset, 'assets/img/plans/push_pull_legs.png');
    });
  });

  test('every replacement cover exists', () {
    for (final old in [
      'gsb.png',
      'candito.png',
      'dumbells.jpg',
      'wendler.png',
      'upperlower.png',
      'Phenq.jpg',
      'Energy.jpg',
      'cardio_1.webp',
      'cardio_2.jpg',
      'cardio_3.webp',
    ]) {
      final cover = planCoverAsset('assets/img/plans/$old')!;
      expect(cover, isNot(contains(old)));
      expect(File(cover).existsSync(), isTrue, reason: cover);
      expect(File('assets/img/plans/$old').existsSync(), isFalse);
    }
  });
}
