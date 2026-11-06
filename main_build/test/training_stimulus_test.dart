import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/training_stimulus.dart';

final today = DateTime(2026, 11, 6);

/// A workout day with one exercise and the given sets (reps, rpe).
Map<String, dynamic> day(
  DateTime date,
  String name,
  List<(int, double?)> sets, {
  List<String> primary = const [],
  List<String> secondary = const [],
}) => {
  'date': date,
  'sessions': [
    {
      'exercises': [
        {
          'name': name,
          'primary': primary,
          'secondary': secondary,
          'sets': [
            for (final (reps, rpe) in sets)
              {'reps': reps, 'kg': 50.0, 'rpe': ?rpe},
          ],
        },
      ],
    },
  ],
};

BodyMeasurement measure(DateTime date, Map<MeasureSite, double> v) =>
    BodyMeasurement(
      date: date,
      readings: {
        for (final e in v.entries) e.key: [e.value],
      },
    );

void main() {
  group('setStimulus', () {
    test('follows the proximity-to-failure curve', () {
      expect(setStimulus(reps: 8, rpe: 10), 1.0);
      expect(setStimulus(reps: 8, rpe: 9), 1.0);
      expect(setStimulus(reps: 8, rpe: 8), 0.9);
      expect(setStimulus(reps: 8, rpe: 7), 0.7);
    });

    test('RPE 6 and below all count the same', () {
      expect(setStimulus(reps: 8, rpe: 6), kEasySetWeight);
      expect(setStimulus(reps: 8, rpe: 3), kEasySetWeight);
    });

    test('low reps are down-weighted, unrated sets get a default', () {
      expect(setStimulus(reps: 3, rpe: 9), closeTo(0.6, 1e-9));
      expect(setStimulus(reps: 8), kUnratedSetWeight);
      expect(setStimulus(reps: 0, rpe: 9), 0);
    });
  });

  group('computeStimulus', () {
    test('weekly sets: full for primary, half for secondary', () {
      // 4 weeks × 3 sets at RPE 9 → 3 effective sets a week.
      final days = [
        for (var w = 0; w < 4; w++)
          day(
            today.subtract(Duration(days: 7 * w)),
            'Bench Press',
            [(8, 9), (8, 9), (8, 9)],
            primary: ['chest'],
            secondary: ['triceps'],
          ),
      ];
      final s = computeStimulus(days, today: today);
      expect(s.weekly[MuscleGroup.chest], closeTo(3, 1e-9));
      expect(s.weekly[MuscleGroup.triceps], closeTo(1.5, 1e-9));
      expect(s.sets, 12);
      expect(s.ratedShare, 1.0);
      expect(s.weeksOfHistory, 4);
    });

    test('ignores sets outside the window but counts them as history', () {
      final s = computeStimulus([
        day(
          today.subtract(const Duration(days: 40)),
          'Squat',
          [(5, 8)],
          primary: ['quads'],
        ),
        day(today, 'Squat', [(5, null)], primary: ['quads']),
      ], today: today);
      expect(s.weekly[MuscleGroup.quads], closeTo(kUnratedSetWeight / 4, 1e-9));
      expect(s.weeksOfHistory, 2);
      expect(s.ratedShare, 0);
    });

    test('workouts saved without per-set data are skipped', () {
      final s = computeStimulus([
        {
          'date': today,
          'sessions': [
            {
              'exercises': [
                {'name': 'Bench Press', 'reps': 24, 'kg': 80},
              ],
            },
          ],
        },
      ], today: today);
      expect(s.weekly, isEmpty);
      expect(s.weeksOfHistory, 0);
    });

    test('falls back to the name when no muscles are stored', () {
      final s = computeStimulus([
        day(today, 'Barbell Squat', [(8, 9)]),
      ], today: today);
      expect(s.weekly.keys, contains(MuscleGroup.quads));
    });
  });

  test('bands', () {
    expect(bandFor(null), StimulusBand.none);
    expect(bandFor(4), StimulusBand.low);
    expect(bandFor(12), StimulusBand.adequate);
    expect(bandFor(25), StimulusBand.high);
  });

  group('calibrate', () {
    final start = today.subtract(const Duration(days: 84));
    const equalStimulus = {
      MuscleGroup.biceps: 10.0,
      MuscleGroup.triceps: 10.0,
      MuscleGroup.quads: 10.0,
      MuscleGroup.hamstrings: 10.0,
      MuscleGroup.adductors: 10.0,
    };

    test('needs 8+ weeks of measurements', () {
      final c = calibrate(
        history: [
          measure(today.subtract(const Duration(days: 20)), {
            MeasureSite.armLeft: 35,
          }),
          measure(today, {MeasureSite.armLeft: 36}),
        ],
        stimulus: equalStimulus,
      );
      expect(c.multipliers, isEmpty);
      expect(c.reason, contains('more'));
    });

    test('a muscle that grew more for the same stimulus gets > 1, '
        'shrunk toward 1 and bounded', () {
      final c = calibrate(
        history: [
          measure(start, {
            MeasureSite.armLeft: 35,
            MeasureSite.armRight: 35,
            MeasureSite.thighLeft: 55,
            MeasureSite.thighRight: 55,
            MeasureSite.waist: 80,
          }),
          measure(today, {
            MeasureSite.armLeft: 37.1, // +6%
            MeasureSite.armRight: 37.1,
            MeasureSite.thighLeft: 56.1, // +2%
            MeasureSite.thighRight: 56.1,
            MeasureSite.waist: 80,
          }),
        ],
        stimulus: equalStimulus,
      );
      final arm = c.of(MuscleGroup.biceps);
      final thigh = c.of(MuscleGroup.quads);
      expect(arm, greaterThan(1));
      expect(thigh, lessThan(1));
      // 12 weeks → 33% of the way: raw arm ratio 1.5 → ≈1.17.
      expect(arm, closeTo(1 + (12 / 36) * 0.5, 0.01));
      expect(c.of(MuscleGroup.chest), 1.0); // not measured
      for (final m in c.multipliers.values) {
        expect(m, inInclusiveRange(kMinResponsiveness, kMaxResponsiveness));
      }
    });

    test('does not learn when the waist grew as fast as the limbs', () {
      final c = calibrate(
        history: [
          measure(start, {
            MeasureSite.armLeft: 35,
            MeasureSite.thighLeft: 55,
            MeasureSite.waist: 80,
          }),
          measure(today, {
            MeasureSite.armLeft: 36,
            MeasureSite.thighLeft: 56,
            MeasureSite.waist: 84,
          }),
        ],
        stimulus: equalStimulus,
      );
      expect(c.multipliers, isEmpty);
      expect(c.reason, contains('fat'));
    });
  });

  test('confidence grows with history, RPE and recent measurements', () {
    final low = confidenceFor(
      weeksOfHistory: 1,
      ratedShare: 0,
      daysSinceMeasurement: null,
    );
    final high = confidenceFor(
      weeksOfHistory: 12,
      ratedShare: 0.9,
      daysSinceMeasurement: 3,
    );
    expect(low.level, ConfidenceLevel.low);
    expect(high.level, ConfidenceLevel.high);
    expect(low.reasons.last, 'No body measurements yet');
  });

  test('ratio tips flag push-heavy training', () {
    final v = buildTrainingVolume(
      days: [
        day(
          today,
          'Bench Press',
          [(8, 9), (8, 9), (8, 9), (8, 9)],
          primary: ['chest'],
        ),
        day(today, 'Barbell Row', [(8, 9)], primary: ['lats']),
      ],
      measurements: const [],
      today: today,
    );
    expect(volumeRatioTips(v).first, contains('more pushing'));
  });
}
