import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/data/exercise_guide_data.dart';
import 'package:main_build/data/exercise_guides.dart';
import 'package:main_build/data/workout_plans.dart';

void main() {
  group('hand-written guides', () {
    test('every exercise in the built-in plans has one', () {
      final missing = [
        for (final plan in kSuggestedPlans)
          for (final day in plan.days ?? const <WorkoutDay>[])
            for (final exercise in day.exercises)
              if (ExerciseGuides.find(exercise) == null)
                '${plan.title}: $exercise',
      ];
      expect(missing, isEmpty);
    });

    test('all follow the same shape', () {
      final all = [...kGuideEntries, for (final p in kPatternGuides) p.entry];
      for (final entry in all) {
        expect(
          entry.steps.length,
          inInclusiveRange(3, 5),
          reason: '${entry.name}: 3–5 steps',
        );
        expect(
          entry.avoid.length,
          inInclusiveRange(1, 3),
          reason: '${entry.name}: 1–3 mistakes',
        );
        for (final line in [...entry.steps, ...entry.avoid]) {
          expect(line.trim(), line, reason: '${entry.name}: "$line"');
          expect(line, endsWith('.'), reason: '${entry.name}: "$line"');
        }
      }
    });

    test('no name or alias points at two different guides', () {
      final owner = <String, String>{};
      final clashes = <String>[];
      for (final entry in kGuideEntries) {
        for (final name in [entry.name, ...entry.aliases]) {
          final key = exerciseGuideKey(name);
          final previous = owner.putIfAbsent(key, () => entry.name);
          if (previous != entry.name) {
            clashes.add('"$name" is in ${entry.name} and $previous');
          }
        }
      }
      expect(clashes, isEmpty);
    });
  });

  group('exercise names', () {
    test('the prescription is split off the name', () {
      expect(splitExerciseName('Bench Press 4×5'), (
        name: 'Bench Press',
        prescription: '4×5',
      ));
      expect(splitExerciseName('Squat 3×3–5').prescription, '3×3–5');
      expect(
        splitExerciseName('Barbell Curl 3 x 12 reps').name,
        'Barbell Curl',
      );
      expect(splitExerciseName('Jump Squats 40 s / 20 s rest'), (
        name: 'Jump Squats',
        prescription: '40 s / 20 s rest',
      ));
      // Steps written as sentences stay whole.
      expect(splitExerciseName('8× (60 s run + 90 s walk)'), (
        name: '8× (60 s run + 90 s walk)',
        prescription: null,
      ));
      expect(
        exerciseBaseName('5 min brisk walk warm-up'),
        '5 min brisk walk warm-up',
      );
    });

    test('spellings of the same exercise share a key', () {
      void same(List<String> names) {
        final keys = names.map(exerciseGuideKey).toSet();
        expect(keys, hasLength(1), reason: '$names → $keys');
      }

      same([
        'Incline DB Press 3×8',
        'Incline Dumbbell Presses',
        'incline dumbbell press (left)',
      ]);
      same(['Tricep Pushdown', 'Triceps Pushdown', 'Tricep Pressdown']);
      same(['Push-ups', 'Pushups', 'push up', 'Push-Up 3×12']);
      same(['V-ups', 'V ups', 'V-up']);
      same(['Calf Raises', 'calf raise']);
      same(["Farmer's Carry", 'Farmers Carry', 'Farmer Carry']);
      same(['Cable Flyes', 'Cable Flies', 'Cable Fly']);
    });

    test('common names from the AI coach find a guide', () {
      final expected = {
        'Barbell Back Squat': 'Squat',
        'Dumbbell Bench Press': 'Dumbbell Press',
        'Romanian Deadlifts': 'Romanian Deadlift',
        'Push-Ups': 'Push-ups',
        'Pull Ups': 'Pull-ups',
        'Seated Cable Rows': 'Seated Cable Row',
        'Tricep Rope Pushdown': 'Tricep Pushdown',
        'Incline Dumbbell Press': 'Incline DB Press',
        'Plank': 'Plank',
        'Farmers Walk': "Farmer's Carry",
        'Lat Pull Down': 'Lat Pulldown',
        // A real exercise, not the walking guide.
        'Walking Lunges': 'Lunges',
      };
      expected.forEach((name, guide) {
        expect(ExerciseGuides.find(name)?.name, guide, reason: name);
      });
    });

    test('other exercises are not forced onto a guide', () {
      for (final name in [
        'Turkish Get-up',
        'Bench Press Narrow Grip',
        'Zercher Squat',
        'Row',
        '',
      ]) {
        expect(ExerciseGuides.find(name), isNull, reason: name);
      }
    });

    test('plan steps written as sentences get the matching guide', () {
      final expected = {
        '5 min brisk walk warm-up': 'Warm-up',
        '5 min cool-down walk': 'Cool-down',
        '8× (60 s run + 90 s walk)': 'Run/walk intervals',
        '20 min continuous run': 'Continuous run',
        '45 min rowing machine or elliptical at zone 2': 'Zone 2 cardio',
        '35 min run or cycle at conversational pace (60–70 % HR max)':
            'Zone 2 cardio',
        '20–30 min light cardio': 'Light cardio',
        '× 3 rounds': 'Rounds',
      };
      expected.forEach((step, guide) {
        expect(ExerciseGuides.find(step)?.name, guide, reason: step);
      });
    });

    test('notes are shared by every name of the same exercise', () {
      expect(
        ExerciseGuides.storageKeyFor('Bench Press 4×5'),
        ExerciseGuides.storageKeyFor('Barbell Bench Press'),
      );
      expect(
        ExerciseGuides.storageKeyFor('Zercher Squat'),
        isNot(ExerciseGuides.storageKeyFor('Squat')),
      );
    });
  });
}
