import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Views/main_app/stats/athlete_page.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';

/// Moves the app clock one day forward (reset in tearDown).
void nextDay() {
  final shifted = DailyTrackingService.clock().add(const Duration(days: 1));
  DailyTrackingService.clock = () => shifted;
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('claims-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await ChallengeClaimService.init();
    await AchievementService.init();
  });

  tearDown(() async {
    DailyTrackingService.clock = DateTime.now;
    // The widget test closes storage itself.
    if (Hive.isBoxOpen('achievements')) {
      await AchievementService.evaluate(announce: false);
      await Hive.close();
    }
    await dir.delete(recursive: true);
  });

  group('ChallengeClaimService', () {
    test('one-time challenges can only be claimed once', () async {
      expect(
        await ChallengeClaimService.claim('run_5k', xp: 250, repeatable: false),
        isTrue,
      );
      expect(
        ChallengeClaimService.isClaimed('run_5k', repeatable: false),
        isTrue,
      );
      nextDay();
      expect(
        await ChallengeClaimService.claim('run_5k', xp: 250, repeatable: false),
        isFalse,
      );
      expect(ChallengeClaimService.totalXp, 250);
    });

    test('daily challenges reset the next day and XP adds up', () async {
      expect(
        await ChallengeClaimService.claim('cardio', xp: 122, repeatable: true),
        isTrue,
      );
      expect(
        await ChallengeClaimService.claim('cardio', xp: 122, repeatable: true),
        isFalse,
      );
      nextDay();
      expect(
        ChallengeClaimService.isClaimed('cardio', repeatable: true),
        isFalse,
      );
      expect(
        await ChallengeClaimService.claim('cardio', xp: 122, repeatable: true),
        isTrue,
      );
      expect(ChallengeClaimService.totalXp, 244);
    });

    test('claimed XP counts toward level and XP achievements', () async {
      await ChallengeClaimService.claim('run_5k', xp: 250, repeatable: false);
      await AchievementService.evaluate(announce: false);

      // 250 claimed + 50 for "XP Starter" (needs 100 XP).
      final level = AchievementService.currentLevel();
      expect(level.totalXp, 300);
      expect(level.level, 3);
      final starter = AchievementService.statuses().firstWhere(
        (s) => s.def.id == 'xp_starter',
      );
      expect(starter.isUnlocked, isTrue);
    });
  });

  // Hive writes are real I/O but the code awaiting them runs on the widget
  // test's fake clock, so alternate real waits and pumps until [done].
  Future<void> flushUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(done(), isTrue, reason: 'background work did not finish');
  }

  testWidgets('claiming on the athlete page is saved and survives reopening', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> openPage() async {
      await tester.pumpWidget(
        const MaterialApp(home: AthleteProfilePage(athleteName: 'Test')),
      );
      await tester.pump();
    }

    await openPage();
    expect(find.text('Rookie Athlete  ·  Level 1'), findsOneWidget);
    expect(find.text('CLAIMED'), findsNothing);

    // The claim triggers an achievement check, which bumps `changes` once
    // all its writes are done.
    final version = AchievementService.changes.value;
    await tester.tap(find.text('CLAIM XP').first);
    await flushUntil(tester, () => AchievementService.changes.value > version);
    // Let the orbs land.
    await tester.pump(const Duration(seconds: 2));

    expect(ChallengeClaimService.totalXp, 122);
    expect(find.text('CLAIMED'), findsOneWidget);

    // Leave and come back: still claimed, XP still counted
    // (122 claimed + 50 for XP Starter = 172 → level 2).
    await tester.pumpWidget(const SizedBox());
    await openPage();
    expect(find.text('CLAIMED'), findsOneWidget);
    expect(find.textContaining('Level 2'), findsOneWidget);

    // Close storage while the fake clock is still running.
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    Hive.close().then((_) => closed = true);
    await flushUntil(tester, () => closed);
  });
}
