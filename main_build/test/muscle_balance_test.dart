import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/muscle_balance.dart';

/// One workout day with exercises at the given e1RMs (muscles resolved
/// from the name, like an old save without stored muscles).
Map<String, dynamic> day(Map<String, double> e1rms) => {
  'date': DateTime(2026, 10, 20),
  'sessions': [
    {
      'exercises': [
        for (final e in e1rms.entries) {'name': e.key, 'e1rm': e.value},
      ],
    },
  ],
  'oneRepMaxes': <String, double>{},
};

void main() {
  group('standardFor', () {
    test('matches specific names before general ones', () {
      expect(standardFor('Romanian Deadlift')!.multiple, 1.25);
      expect(standardFor('Barbell Deadlift')!.multiple, 1.75);
      expect(standardFor('Front Squat')!.multiple, 1.15);
      expect(standardFor('Leg Curl')!.multiple, 0.70);
      expect(standardFor('Barbell Curl')!.multiple, 0.50);
    });

    test('dumbbell variants use per-dumbbell standards', () {
      expect(standardFor('Dumbbell Bench Press')!.multiple, 0.38);
      expect(standardFor('DB Row')!.multiple, 0.42);
      expect(standardFor('Bench Press')!.multiple, 1.10);
    });

    test('bodyweight and core moves are not scored', () {
      expect(standardFor('Pull-up'), isNull);
      expect(standardFor('Plank'), isNull);
    });
  });

  group('computeMuscleBalance', () {
    test('lifting exactly at the standards is balanced everywhere', () {
      final b = computeMuscleBalance([
        day({'Bench Press': 110, 'Squat': 145, 'Barbell Row': 95}),
      ]);
      expect(b.hasEnoughData, isTrue);
      for (final d in b.deviation.values) {
        expect(d.abs(), lessThan(1e-9));
      }
      expect(b.score, 100);
      expect(balanceTips(b), isEmpty);
    });

    test(
      'equally weak everywhere is still balanced (relative, not absolute)',
      () {
        final b = computeMuscleBalance([
          day({'Bench Press': 55, 'Squat': 72.5, 'Barbell Row': 47.5}),
        ]);
        expect(b.score, 100);
      },
    );

    test('a strong chest and weak back show up, with a tip', () {
      final b = computeMuscleBalance([
        day({
          'Bench Press': 150, // well above the others
          'Squat': 145,
          'Leg Curl': 70,
          'Barbell Row': 70, // well below
          'Overhead Press': 70,
        }),
      ]);
      expect(b.deviation[MuscleGroup.chest]!, greaterThan(0.3));
      expect(b.deviation[MuscleGroup.lats]!, lessThan(-0.2));
      expect(balanceColor(b.deviation[MuscleGroup.chest]), kBalanceAhead);
      expect(
        balanceColor(b.deviation[MuscleGroup.lats]),
        isNot(kBalanceBalanced),
      );
      expect(b.score, lessThan(100));
      expect(balanceTips(b).first, startsWith('Your chest is'));
    });

    test('tips use "are" for plural muscle names', () {
      final b = computeMuscleBalance([
        day({
          'Bench Press': 100,
          'Squat': 140,
          'Barbell Row': 100,
          'Standing Calf Raise': 20, // far below the rest
        }),
      ]);
      final tips = balanceTips(b, max: 10);
      expect(tips, contains(startsWith('Calves are lagging')));
      expect(tips.join(' '), isNot(contains('Calves is')));
    });

    test('keeps the best e1RM per exercise across days', () {
      final b = computeMuscleBalance([
        day({'Bench Press': 60, 'Squat': 145, 'Barbell Row': 95}),
        day({'Bench Press': 110}),
      ]);
      expect(b.deviation[MuscleGroup.chest]!.abs(), lessThan(1e-9));
    });

    test('old saves fall back to the stored main-lift 1RMs', () {
      final b = computeMuscleBalance([
        {
          'date': DateTime(2026, 10, 20),
          'sessions': [
            {
              'exercises': [
                {'name': 'Bench Press', 'reps': 20, 'kg': 80},
              ],
            },
          ],
          'oneRepMaxes': {'bench': 110.0, 'squat': 145.0, 'deadlift': 175.0},
        },
      ]);
      expect(b.hasEnoughData, isTrue);
      expect(b.index.keys, containsAll([MuscleGroup.chest, MuscleGroup.quads]));
    });

    test('stored muscle lists win over the name', () {
      final b = computeMuscleBalance([
        {
          'date': DateTime(2026, 10, 20),
          'sessions': [
            {
              'exercises': [
                {
                  'name': 'Bench Press',
                  'e1rm': 110.0,
                  'primary': ['triceps'],
                  'secondary': <String>[],
                },
              ],
            },
          ],
          'oneRepMaxes': <String, double>{},
        },
      ]);
      expect(b.index.keys, [MuscleGroup.triceps]);
    });

    test('too few muscles means no score and all grey', () {
      final b = computeMuscleBalance([
        day({'Leg Extension': 90}),
      ]);
      expect(b.hasEnoughData, isFalse);
      expect(b.score, isNull);
      expect(balanceColor(b.deviation[MuscleGroup.quads]), kBalanceNoData);
      expect(b.noData, contains(MuscleGroup.calves));
    });

    test('core muscles are never scored or listed as missing data', () {
      final b = computeMuscleBalance([
        {
          'date': DateTime(2026, 10, 20),
          'sessions': [
            {
              'exercises': [
                {
                  'name': 'Squat',
                  'e1rm': 145.0,
                  'primary': ['quads'],
                  'secondary': ['abs', 'obliques'],
                },
              ],
            },
          ],
          'oneRepMaxes': <String, double>{},
        },
      ]);
      expect(b.index.keys, [MuscleGroup.quads]);
      expect(b.noData, isNot(contains(MuscleGroup.abs)));
      expect(b.noData, isNot(contains(MuscleGroup.obliques)));
      expect(b.noData, contains(MuscleGroup.chest));
    });

    test('women: the upper/lower adjustment changes the comparison', () {
      final logs = [
        day({'Bench Press': 60, 'Squat': 100, 'Barbell Row': 52}),
      ];
      final male = computeMuscleBalance(logs);
      final female = computeMuscleBalance(logs, female: true);
      expect(
        female.deviation[MuscleGroup.chest]!,
        greaterThan(male.deviation[MuscleGroup.chest]!),
      );
    });
  });

  test('balanceColor bands', () {
    expect(balanceColor(null), kBalanceNoData);
    expect(balanceColor(0.09), kBalanceBalanced);
    expect(balanceColor(-0.09), kBalanceBalanced);
    expect(balanceColor(0.30), kBalanceAhead);
    expect(balanceColor(-0.45), kBalanceLagging);
    final mid = balanceColor(-0.20);
    expect(mid, isNot(kBalanceBalanced));
    expect(mid, isNot(kBalanceLagging));
  });
}
