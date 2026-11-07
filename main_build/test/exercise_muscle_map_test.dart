import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/Models/exercise.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/exercise_muscle_map.dart';

void main() {
  // Cached asset loads belong to the test that made them; start fresh.
  setUp(() => (rootBundle as CachingAssetBundle).clear());

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(60, 60),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Center(
          child: SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    );
    // The coloured SVGs are built asynchronously from the bundled assets.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      final drawn =
          find.byType(SvgPicture).evaluate().isNotEmpty ||
          find.byType(Icon).evaluate().isNotEmpty;
      if (drawn) break;
    }
  }

  testWidgets('a lift shows its muscles on one figure in a small box', (
    tester,
  ) async {
    await show(tester, ExerciseMuscleMap.fromMap({'name': 'Bench Press'}));
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('a wide box shows the front and back', (tester) async {
    await show(
      tester,
      ExerciseMuscleMap.fromMap({'name': 'Barbell Squat'}),
      size: const Size(360, 220),
    );
    expect(find.byType(SvgPicture), findsNWidgets(2));
  });

  testWidgets('library muscles are used even when the name is unknown', (
    tester,
  ) async {
    const exercise = Exercise(
      id: '1',
      name: 'Mystery move',
      bodyPart: 'arms',
      target: 'Biceps',
      equipment: 'dumbbell',
    );
    await show(tester, ExerciseMuscleMap.fromExercise(exercise));
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('cardio and unknown steps get an icon card', (tester) async {
    await show(
      tester,
      ExerciseMuscleMap.fromMap({'name': '5 min warm-up walk'}),
    );
    expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);

    await show(tester, ExerciseMuscleMap.fromMap({'name': 'Turkish get-up'}));
    expect(find.byIcon(Icons.fitness_center_rounded), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
  });

  group('exercise photos', () {
    test('the photo address comes from imageUrl, gifUrl or images', () {
      const url = 'https://wger.de/media/exercise-images/91/Crunches-1.png';
      expect(exercisePhotoUrl({'imageUrl': url}), url);
      expect(exercisePhotoUrl({'gifUrl': url}), url);
      expect(
        exercisePhotoUrl({
          'images': [url],
        }),
        url,
      );
      // Older saves kept only the file name, which can't be resolved.
      expect(
        exercisePhotoUrl({
          'images': ['Crunches-1.png'],
        }),
        isNull,
      );
      expect(exercisePhotoUrl({'name': 'Squat'}), isNull);
    });

    test('a saved exercise keeps its full photo address', () {
      const url = 'https://wger.de/media/exercise-images/91/Crunches-1.png';
      const exercise = Exercise(
        id: '1',
        name: 'Crunches',
        bodyPart: 'abs',
        target: 'Rectus abdominis',
        equipment: 'none',
        gifUrl: url,
      );
      final saved = exercise.toJson();
      expect(exercisePhotoUrl(saved), url);
      expect(Exercise.fromJson(saved).gifUrl, url);
    });
  });
}
