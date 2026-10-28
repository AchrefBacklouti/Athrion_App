import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/recovery_ai_service.dart';
import 'package:xml/xml.dart';

void main() {
  group('silhouette ids', () {
    const fronts = ['face.svg', 'face_light.svg'];
    const backs = ['back.svg', 'back_light.svg'];

    Set<String> idsIn(String file) => XmlDocument.parse(
      File('assets/img/anatomy/$file').readAsStringSync(),
    ).descendantElements.map((e) => e.getAttribute('id')).nonNulls.toSet();

    test('every mapped id exists in each front or back SVG', () {
      final frontIds = fronts.map(idsIn).toList();
      final backIds = backs.map(idsIn).toList();
      for (final m in MuscleGroup.values) {
        for (final id in m.svgIds) {
          final inFront = frontIds.every((ids) => ids.contains(id));
          final inBack = backIds.every((ids) => ids.contains(id));
          expect(inFront || inBack, isTrue, reason: '${m.name}: "$id"');
        }
      }
    });
  });

  group('ExerciseMuscleResolver', () {
    Set<MuscleGroup> primary(Map<String, dynamic> e) =>
        ExerciseMuscleResolver.resolve(e).primary;

    test('uses stored wger muscles first', () {
      final m = ExerciseMuscleResolver.resolve({
        'name': 'Some Press',
        'primaryMuscles': ['Chest'],
        'secondaryMuscles': ['Triceps', 'Anterior deltoid'],
      });
      expect(m.primary, {MuscleGroup.chest});
      expect(m.secondary, {MuscleGroup.triceps, MuscleGroup.shoulders});
    });

    test('falls back to the name for "General" exercises', () {
      Map<String, dynamic> general(String name) => {
        'name': name,
        'primaryMuscles': ['General'],
      };
      expect(primary(general('Bench Press 4×5')), {MuscleGroup.chest});
      expect(primary(general('Squats')), {
        MuscleGroup.quads,
        MuscleGroup.glutes,
      });
      expect(
        primary(general('Romanian Deadlift')),
        contains(MuscleGroup.hamstrings),
      );
      expect(primary(general('Leg Curl')), {MuscleGroup.hamstrings});
      expect(primary(general('Barbell Curl')), {MuscleGroup.biceps});
      expect(primary(general('Bulgarian Split Squat')), {
        MuscleGroup.quads,
        MuscleGroup.glutes,
      });
      expect(primary(general('Pull-ups')), {MuscleGroup.lats});
      expect(primary(general('Something Unknown')), isEmpty);
    });
  });

  group('MuscleRecoveryService', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('muscle-recovery-');
      Hive.init(dir.path);
      await DailyTrackingService.init();
      await MuscleRecoveryService.init();
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('status bands', () {
      expect(MuscleRecoveryService.statusFor(0), RecoveryStatus.fatigued);
      expect(MuscleRecoveryService.statusFor(29.9), RecoveryStatus.fatigued);
      expect(MuscleRecoveryService.statusFor(30), RecoveryStatus.recovering);
      expect(MuscleRecoveryService.statusFor(89.9), RecoveryStatus.recovering);
      expect(MuscleRecoveryService.statusFor(90), RecoveryStatus.recovered);
    });

    test('untrained muscles have no state', () {
      expect(MuscleRecoveryService.allStates(), isEmpty);
    });

    test('completed exercises mark their muscles fatigued', () async {
      final version = MuscleRecoveryService.changes.value;
      final trained = await MuscleRecoveryService.recordWorkout(
        exercises: [
          {
            'name': 'Bench Press',
            'primaryMuscles': ['General'],
          },
          {
            'name': 'Squats',
            'primaryMuscles': ['General'],
          },
        ],
        inputs: {
          'Bench Press': {
            'set1_reps': '5',
            'set1_kg': '80',
            'set1_checked': 'true',
            'set2_reps': '5',
            'set2_kg': '80',
            'set2_checked': 'true',
          },
          // Not done — no set ticked.
          'Squats': {
            'set1_reps': '5',
            'set1_kg': '100',
            'set1_checked': 'false',
          },
        },
      );

      expect(trained, {
        MuscleGroup.chest,
        MuscleGroup.triceps,
        MuscleGroup.shoulders,
      });
      final chest = MuscleRecoveryService.stateOf(MuscleGroup.chest)!;
      expect(chest.status, RecoveryStatus.fatigued);
      expect(chest.lastSessionSets, 2);
      expect(
        MuscleRecoveryService.stateOf(MuscleGroup.triceps)!.lastSessionSets,
        1,
      );
      expect(MuscleRecoveryService.stateOf(MuscleGroup.quads), isNull);
      expect(MuscleRecoveryService.changes.value, version + 1);
    });

    // 6 ticked bench sets, unrated → chest needs exactly 60h.
    final t0 = DateTime(2026, 1, 1, 10);
    Future<void> benchSixSets({String rpe = '0'}) =>
        MuscleRecoveryService.recordWorkout(
          date: t0,
          exercises: [
            {'name': 'Bench Press'},
          ],
          inputs: {
            'Bench Press': {
              for (var s = 1; s <= 6; s++) ...{
                'set${s}_reps': '5',
                'set${s}_kg': '80',
                'set${s}_rpe': rpe,
                'set${s}_checked': 'true',
              },
            },
          },
        );
    MuscleRecoveryState chestAt(double hours) => MuscleRecoveryService.stateOf(
      MuscleGroup.chest,
      now: t0.add(Duration(minutes: (hours * 60).round())),
    )!;

    test('base recovery goes red → yellow → green over time', () async {
      await benchSixSets();
      expect(chestAt(0).recoveryHours, 60);
      expect(chestAt(0).recovery, 0);
      expect(chestAt(12).status, RecoveryStatus.fatigued); // 18%
      expect(chestAt(20).status, RecoveryStatus.recovering); // 30%
      expect(chestAt(30).recovery, closeTo(45, 0.01));
      expect(chestAt(59).status, RecoveryStatus.recovering);
      expect(chestAt(60).status, RecoveryStatus.recovered); // 90%
      expect(chestAt(75).recovery, 100);
      expect(chestAt(500).recovery, 100);
    });

    test('volume, intensity and muscle size scale recovery time', () {
      double hours(MuscleGroup m, double sets, [double? rpe]) =>
          MuscleRecoveryService.recoveryHoursFor(
            m,
            sets: sets,
            averageRpe: rpe,
          );
      expect(hours(MuscleGroup.chest, 6), 60);
      expect(hours(MuscleGroup.biceps, 6), 48);
      expect(hours(MuscleGroup.quads, 6), 72);
      expect(hours(MuscleGroup.chest, 2), closeTo(48, 0.01)); // ×0.8
      expect(hours(MuscleGroup.chest, 30), closeTo(84, 0.01)); // ×1.4 cap
      expect(hours(MuscleGroup.chest, 6, 10), closeTo(68.4, 0.01)); // ×1.14
      expect(hours(MuscleGroup.chest, 6, 6), closeTo(51.6, 0.01)); // ×0.86
    });

    test('rated RPE is stored and lengthens recovery', () async {
      await benchSixSets(rpe: '10');
      expect(chestAt(0).averageRpe, 10);
      expect(chestAt(0).recoveryHours, closeTo(68.4, 0.01));
    });

    test(
      'AI adjustment is clamped, fades out, and resets on training',
      () async {
        await benchSixSets();
        await MuscleRecoveryService.setAiAdjustment(
          MuscleGroup.chest,
          -50,
          reason: 'Two nights of poor sleep.',
        );
        final s = chestAt(30); // base 45%
        expect(s.aiAdjustment, -20);
        expect(s.aiReason, 'Two nights of poor sleep.');
        expect(s.recovery, closeTo(45 - 20 * 0.55, 0.01));
        // A negative verdict delays green but can't block it.
        expect(chestAt(75).recovery, 100);

        await benchSixSets();
        expect(chestAt(30).aiAdjustment, 0);
        expect(chestAt(30).recovery, closeTo(45, 0.01));
      },
    );
  });

  group('RecoveryAiService.parseAdjustments', () {
    const trained = {MuscleGroup.chest, MuscleGroup.triceps};

    test('clamps and keeps only trained muscles', () {
      final result = RecoveryAiService.parseAdjustments(
        '{"adjustments": ['
        '{"muscle": "chest", "adjustment": -35, "reason": "Alcohol"},'
        '{"muscle": "triceps", "adjustment": 5, "reason": "Slept well"},'
        '{"muscle": "quads", "adjustment": 10, "reason": "Not trained"},'
        '{"muscle": "neck", "adjustment": 10, "reason": "Unknown"}'
        ']}',
        allowed: trained,
      );
      expect(
        {for (final a in result) a.muscle: a.points},
        {MuscleGroup.chest: -20, MuscleGroup.triceps: 5},
      );
    });

    test('ignores malformed entries', () {
      expect(
        RecoveryAiService.parseAdjustments(
          '{"adjustments": [{"muscle": "chest", "adjustment": "lots"}]}',
          allowed: trained,
        ),
        isEmpty,
      );
      expect(
        RecoveryAiService.parseAdjustments('[]', allowed: trained),
        isEmpty,
      );
    });
  });
}
