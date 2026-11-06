import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';

Map<String, dynamic> day(
  DateTime date, {
  List<Map<String, dynamic>> sessions = const [
    {'totalVolume': 1000.0},
  ],
  Map<String, double> maxes = const {},
}) => {'date': date, 'sessions': sessions, 'oneRepMaxes': maxes};

Set<String> ids(Iterable<AchievementDef> defs) => {for (final d in defs) d.id};

void main() {
  final today = DateTime(2026, 10, 28);

  group('UserStats.fromHistory', () {
    test('counts workouts, volume, cardio, early birds and best lifts', () {
      final stats = UserStats.fromHistory([
        day(
          DateTime(2026, 10, 1),
          sessions: [
            {
              'totalVolume': 500.0,
              'planCategory': 'cardio',
              'completedAt': '2026-10-01T06:30:00.000',
            },
            {'totalVolume': 1500.0, 'completedAt': '2026-10-01T18:00:00.000'},
          ],
          maxes: {'bench': 100},
        ),
        day(DateTime(2026, 10, 5), maxes: {'bench': 110, 'deadlift': 180}),
        day(DateTime(2026, 10, 6), sessions: const []),
      ], today: today);
      expect(stats.totalWorkouts, 3);
      expect(stats.totalVolumeKg, 3000);
      expect(stats.cardioSessions, 1);
      expect(stats.earlyBirdSessions, 1);
      expect(stats.bestOneRepMax, {'bench': 110, 'deadlift': 180});
    });

    test('streaks count consecutive days with a workout', () {
      final stats = UserStats.fromHistory([
        for (final d in [1, 2, 3, 4, 10, 11]) day(DateTime(2026, 10, d)),
        // A day with no sessions breaks nothing and adds nothing.
        day(DateTime(2026, 10, 12), sessions: const []),
        day(DateTime(2026, 10, 27)),
        day(DateTime(2026, 10, 28)),
      ], today: today);
      expect(stats.bestWorkoutStreak, 4);
      expect(stats.currentWorkoutStreak, 2);
    });

    test('current streak survives until the end of the next day', () {
      List<Map<String, dynamic>> history() => [
        day(DateTime(2026, 10, 26)),
        day(DateTime(2026, 10, 27)),
      ];
      expect(
        UserStats.fromHistory(history(), today: today).currentWorkoutStreak,
        2,
      );
      expect(
        UserStats.fromHistory(
          history(),
          today: DateTime(2026, 10, 29),
        ).currentWorkoutStreak,
        0,
      );
    });

    test('streaks cross month boundaries', () {
      final stats = UserStats.fromHistory([
        day(DateTime(2026, 9, 30)),
        day(DateTime(2026, 10, 1)),
      ], today: today);
      expect(stats.bestWorkoutStreak, 2);
    });
  });

  group('LevelInfo', () {
    test('level n costs 100 × n more XP', () {
      expect(LevelInfo.xpToReach(1), 0);
      expect(LevelInfo.xpToReach(2), 100);
      expect(LevelInfo.xpToReach(5), 1000);

      final l = LevelInfo.fromXp(350);
      expect(l.level, 3); // 300 reached, 600 for level 4
      expect(l.xpIntoLevel, 50);
      expect(l.xpForLevel, 300);
      expect(LevelInfo.fromXp(999).level, 4);
      expect(LevelInfo.fromXp(1000).level, 5);
    });
  });

  group('AchievementService.newlyMet', () {
    test('nothing for a new user', () {
      expect(AchievementService.newlyMet(const UserStats(), {}), isEmpty);
    });

    test('XP from one unlock can chain into the next', () {
      // 1 workout = 50 XP → First Step (+100) → 150 XP → XP Starter (+50).
      final found = AchievementService.newlyMet(
        const UserStats(totalWorkouts: 1),
        {},
      );
      expect(ids(found), {'first_workout', 'xp_starter'});
      // Already-unlocked ones aren't returned again.
      expect(
        AchievementService.newlyMet(
          const UserStats(totalWorkouts: 1),
          ids(found),
        ),
        isEmpty,
      );
    });

    test('streaks, early bird and cardio', () {
      final found = AchievementService.newlyMet(
        const UserStats(
          totalWorkouts: 7,
          bestWorkoutStreak: 7,
          earlyBirdSessions: 1,
          cardioSessions: 50,
        ),
        {},
      );
      expect(ids(found), containsAll({'streak_7', 'early_bird', 'cardio_50'}));
      expect(ids(found), isNot(contains('streak_30')));
    });

    test('Strength Legend needs a 2× bodyweight deadlift', () {
      AchievementDef legend() => AchievementService.byId('deadlift_2x_bw')!;
      AchievementContext ctx(double? bw, double? dl) => AchievementContext(
        UserStats(
          bodyweightKg: bw,
          bestOneRepMax: {if (dl != null) 'deadlift': dl},
        ),
        LevelInfo.fromXp(0),
      );
      expect(legend().progress(ctx(80, 120)), 75);
      expect(legend().isMet(ctx(80, 159)), isFalse);
      expect(legend().isMet(ctx(80, 160)), isTrue);
      expect(legend().progress(ctx(null, 300)), 0); // unknown bodyweight
      expect(legend().progress(ctx(80, null)), 0);
    });

    test('every definition has a unique id', () {
      final all = AchievementService.catalog.map((a) => a.id).toList();
      expect(all.toSet().length, all.length);
    });
  });

  group('AchievementService with storage', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('achievements-');
      Hive.init(dir.path);
      await DailyTrackingService.init();
      await ChallengeClaimService.init();
    });

    tearDown(() async {
      await AchievementService.evaluate(announce: false);
      await Hive.close();
      await dir.delete(recursive: true);
    });

    Future<void> recordWorkout({DateTime? completedAt}) =>
        DailyTrackingService.recordWorkout(
          planTitle: 'Plan',
          dayName: 'Day 1',
          durationSeconds: 60,
          inputs: const {},
          completedAt: completedAt,
        );

    test(
      'unlocks history retroactively on startup without announcing',
      () async {
        await recordWorkout();
        final announced = <List<AchievementDef>>[];
        final sub = AchievementService.unlockedStream.listen(announced.add);

        await AchievementService.init();
        await pumpEventQueue();

        final statuses = {
          for (final s in AchievementService.statuses()) s.def.id: s,
        };
        expect(statuses['first_workout']!.isUnlocked, isTrue);
        expect(statuses['first_workout']!.isNew, isTrue);
        expect(statuses['streak_7']!.isUnlocked, isFalse);
        expect(statuses['streak_7']!.progressLabel, '1 / 7');
        expect(announced, isEmpty);
        await sub.cancel();
      },
    );

    test('a recorded workout unlocks and announces', () async {
      await AchievementService.init();
      final announced = Completer<List<AchievementDef>>();
      final sub = AchievementService.unlockedStream.listen(announced.complete);

      await recordWorkout(
        completedAt: DateTime(2026, 10, 28, 6, 15), // before 7 AM
      );
      final defs = await announced.future.timeout(const Duration(seconds: 5));
      expect(ids(defs), containsAll({'first_workout', 'early_bird'}));

      // 50 workout XP + 100 + 50 + 150 achievement XP.
      expect(AchievementService.currentLevel().totalXp, 350);
      await sub.cancel();
    });

    test('markAllSeen clears the new flags', () async {
      await recordWorkout();
      await AchievementService.init();
      expect(AchievementService.statuses().any((s) => s.isNew), isTrue);

      await AchievementService.markAllSeen();
      expect(AchievementService.statuses().any((s) => s.isNew), isFalse);
    });

    test('a workout that raises the level announces a level-up', () async {
      await AchievementService.init();
      final levelUp = Completer<LevelUp>();
      final sub = AchievementService.levelUpStream.listen(levelUp.complete);

      await recordWorkout(completedAt: DateTime(2026, 10, 28, 6, 15));
      final up = await levelUp.future.timeout(const Duration(seconds: 5));
      // 350 XP: level 1 → 3.
      expect(up.from, 1);
      expect(up.to.level, 3);
      expect(up.levelsGained, 2);
      expect(up.newRank, isFalse);
      await sub.cancel();
    });

    test('existing levels are not celebrated on startup', () async {
      await recordWorkout();
      final levelUps = <LevelUp>[];
      final sub = AchievementService.levelUpStream.listen(levelUps.add);

      await AchievementService.init();
      await pumpEventQueue();

      expect(AchievementService.currentLevel().level, greaterThan(1));
      expect(levelUps, isEmpty);
      await sub.cancel();
    });
  });
}
