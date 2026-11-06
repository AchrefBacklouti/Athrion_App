import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Theme/theme_provider.dart';
import 'package:main_build/Theme/theme_scope.dart';
import 'package:main_build/Views/main_app/stats/fitness_overview_page.dart';
import 'package:main_build/Views/main_app/stats/stats_page_content.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/Views/main_app/stats/body_measurements_page.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/Views/main_app/stats/athlete_page.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fitness-overview-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await MuscleRecoveryService.init();
    await BodyMeasurementService.init();
    await ChallengeClaimService.init();
    await AchievementService.init();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  testWidgets('stats page shows a card that opens the overview page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ThemeScope(
        controller: ThemeProvider(),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: StatsPageContent()),
        ),
      ),
    );

    // The silhouette and toggle live only on the overview page now.
    expect(find.text('Fitness Overview'), findsOneWidget);
    expect(find.text('See how your muscles are doing'), findsOneWidget);
    expect(find.text('Add test weight entry'), findsNothing);
    expect(find.text('Recent Progress'), findsOneWidget);
    expect(find.byType(AnatomyView), findsNothing);
    expect(find.text('Recovery Overview:'), findsNothing);

    await tester.tap(find.text('See how your muscles are doing'));
    await tester.pumpAndSettle();

    expect(find.byType(FitnessOverviewPage), findsOneWidget);
    expect(find.text('Recovery Overview:'), findsOneWidget);
    expect(find.text('Recovery details'), findsOneWidget);
    expect(find.text('Not trained'), findsOneWidget);
    expect(find.byType(AnatomyView), findsOneWidget);

    // Balance view swaps the details for the balance score.
    await tester.tap(find.text('Balance'));
    await tester.pumpAndSettle();
    expect(find.text('Balance Overview:'), findsOneWidget);
    expect(find.text('Balance Score'), findsOneWidget);
    expect(find.text('Recovery details'), findsNothing);

    // Measurements card sits under both balance views.
    expect(find.text('Body measurements'), findsOneWidget);

    // Volume view: confidence and the empty state.
    await tester.tap(find.text('Volume'));
    await tester.pumpAndSettle();
    expect(find.text('Training Volume:'), findsOneWidget);
    expect(find.text('Low confidence'), findsOneWidget);
    expect(find.text('Balance Score'), findsNothing);

    await tester.tap(find.text("What's RPE?"));
    await tester.pumpAndSettle();
    expect(find.text('What is RPE?'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Measure'));
    await tester.pumpAndSettle();
    expect(find.byType(BodyMeasurementsPage), findsOneWidget);
    expect(find.text('How to measure'), findsOneWidget);
  });

  testWidgets('Hunter Status shows live XP and opens the athlete page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ThemeScope(
        controller: ThemeProvider(),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: StatsPageContent()),
        ),
      ),
    );

    // Live data instead of the old placeholder text.
    expect(find.text('LV 1 · ROOKIE ATHLETE'), findsOneWidget);
    expect(find.text('0 / 100 XP'), findsOneWidget);
    expect(find.text('USER PROFILE'), findsNothing);

    // Tapping anywhere on the card (not just the avatar) opens the page.
    await tester.tap(find.text('[ HUNTER STATUS ]'));
    await tester.pumpAndSettle();
    expect(find.byType(AthleteProfilePage), findsOneWidget);
    expect(find.text('Rookie Athlete  ·  Level 1'), findsOneWidget);
  });
}
