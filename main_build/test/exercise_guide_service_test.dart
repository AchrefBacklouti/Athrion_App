import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/exercise_cache_service.dart';
import 'package:main_build/data/exercise_guide_service.dart';
import 'package:main_build/data/exercise_guides.dart';
import 'package:main_build/data/gemini_client.dart';

void main() {
  late Directory dir;
  final realModel = ExerciseGuideService.callModel;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('exercise-guides-');
    Hive.init(dir.path);
    await ExerciseCacheService.init();
    await ExerciseGuideService.init();
    ExerciseGuideService.resetLibrary();
  });

  tearDown(() async {
    ExerciseGuideService.callModel = realModel;
    await Hive.close();
    await dir.delete(recursive: true);
  });

  /// The library on the device, in the cache's JSON form.
  Future<void> library(Map<String, List<String>> instructionsByName) {
    var id = 0;
    return ExerciseCacheService.saveForTesting([
      for (final MapEntry(key: name, value: text) in instructionsByName.entries)
        {
          'id': '${id++}',
          'name': name,
          'category': 'strength',
          'primaryMuscles': <String>[],
          'secondaryMuscles': <String>[],
          'equipment': 'barbell',
          'images': <String>[],
          'instructions': text,
        },
    ]);
  }

  String coachReply({
    bool known = true,
    List<String> steps = const ['Do a.', 'Do b.', 'Do c.'],
    List<String> avoid = const ['**Bad** thing.'],
  }) => jsonEncode({'known': known, 'steps': steps, 'avoid': avoid});

  group('choosing a guide', () {
    test('a hand-written guide comes before text saved with it', () {
      final guide = ExerciseGuideService.guideFor({
        'name': 'Bench Press',
        'instructions': ['Library text.'],
      });
      expect(guide?.source, GuideSource.builtIn);
      expect(guide?.numbered, isTrue);
    });

    test("the library's text saved with the exercise", () {
      final guide = ExerciseGuideService.guideFor({
        'name': 'Zercher Squat',
        'instructions': ['Hold the bar in your elbows.\nSquat down.'],
      });
      expect(guide?.source, GuideSource.library);
      expect(guide?.steps, ['Hold the bar in your elbows.', 'Squat down.']);
      expect(guide?.numbered, isFalse);
    });

    test('a note written into the plan', () {
      final guide = ExerciseGuideService.guideFor({
        'name': 'Zercher Squat',
        'notes': 'Pause at the bottom.',
      });
      expect(guide?.source, GuideSource.plan);
    });

    test('nothing when there is no text anywhere', () {
      expect(ExerciseGuideService.guideFor({'name': 'Zercher Squat'}), isNull);
    });
  });

  group('library match by name', () {
    setUp(
      () => library({
        'Zercher Squats': ['Zercher text.'],
        'Lateral Raises on Cable': ['Cable raise text.'],
        'Landmine Press (Kneeling)': ['Landmine text.'],
        'Dumbbell Snatch Single Arm Left': ['Snatch text.'],
        'Good Morning Seated': ['Short.'],
        'Good Morning Banded Seated': ['Much longer text for this one.'],
        'Hang Clean From Blocks With Pause': ['Hang clean text.'],
      }),
    );

    test('the same name, in another spelling', () {
      final guide = ExerciseGuideService.guideFor({
        'name': 'Zercher Squat 3×8',
      });
      expect(guide?.source, GuideSource.library);
      expect(guide?.steps, ['Zercher text.']);
      expect(guide?.libraryName, 'Zercher Squats');
    });

    test('a close name with all the same words', () {
      expect(
        ExerciseGuideService.libraryGuideFor('Cable Lateral Raise')?.steps,
        ['Cable raise text.'],
      );
      expect(ExerciseGuideService.libraryGuideFor('Landmine Press')?.steps, [
        'Landmine text.',
      ]);
      // Sides don't count as extra words.
      expect(
        ExerciseGuideService.libraryGuideFor(
          'Single Arm Dumbbell Snatch',
        )?.steps,
        ['Snatch text.'],
      );
    });

    test('the closest name wins over a longer text', () {
      expect(
        ExerciseGuideService.libraryGuideFor('Seated Good Morning')?.steps,
        ['Short.'],
      );
    });

    test('not when the names are too far apart', () {
      // One word only matches exactly; more than two extra words is too
      // far, and so are names missing one of the words.
      expect(ExerciseGuideService.libraryGuideFor('Snatch'), isNull);
      expect(ExerciseGuideService.libraryGuideFor('Hang Clean'), isNull);
      expect(ExerciseGuideService.libraryGuideFor('Power Snatch'), isNull);
    });
  });

  group('the coach', () {
    test('writes a guide once, and it is saved', () async {
      final prompts = <String>[];
      ExerciseGuideService.callModel = (prompt) async {
        prompts.add(prompt);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return coachReply();
      };

      // Two taps at once still make one request.
      final results = await Future.wait([
        ExerciseGuideService.askCoach('Zercher Carry 3×20'),
        ExerciseGuideService.askCoach('Zercher Carry'),
      ]);
      expect(prompts, ['Exercise: Zercher Carry']);
      expect(results.first.steps, ['Do a.', 'Do b.', 'Do c.']);
      expect(results.first.avoid, ['Bad thing.']);
      expect(results.first.source, GuideSource.coach);

      final saved = ExerciseGuideService.guideFor({'name': 'Zercher Carry'});
      expect(saved?.source, GuideSource.coach);
      expect(saved?.steps, ['Do a.', 'Do b.', 'Do c.']);
    });

    test('says so when it cannot write one', () async {
      for (final reply in [
        coachReply(known: false, steps: [], avoid: []),
        coachReply(steps: ['Only one step.']),
        'not json',
      ]) {
        ExerciseGuideService.callModel = (_) async => reply;
        await expectLater(
          ExerciseGuideService.askCoach('Made-up move'),
          throwsA(isA<CoachGuideUnavailable>()),
          reason: reply,
        );
      }
      expect(ExerciseGuideService.savedCoachGuide('Made-up move'), isNull);
    });

    test('passes connection errors on and saves nothing', () async {
      ExerciseGuideService.callModel = (_) async =>
          throw const GeminiHttpError(403);
      await expectLater(
        ExerciseGuideService.askCoach('Zercher Carry'),
        throwsA(
          isA<GeminiHttpError>().having((e) => e.keyRejected, 'key', true),
        ),
      );
      expect(ExerciseGuideService.savedCoachGuide('Zercher Carry'), isNull);
    });

    test('keeps at most 6 steps and 4 mistakes', () {
      final guide = ExerciseGuideService.parseCoachReply(
        coachReply(
          steps: [for (var i = 0; i < 9; i++) 'Step $i.'],
          avoid: [for (var i = 0; i < 9; i++) 'Mistake $i.', '  '],
        ),
      );
      expect(guide.steps, hasLength(6));
      expect(guide.avoid, hasLength(4));
    });
  });

  group('notes', () {
    test('are trimmed, shared between names, and deleted when empty', () async {
      await ExerciseGuideService.saveNote('Bench Press 4×5', '  Seat on 4  ');
      expect(ExerciseGuideService.noteFor('Barbell Bench Press'), 'Seat on 4');
      expect(ExerciseGuideService.noteFor('Squat'), '');

      await ExerciseGuideService.saveNote('Bench Press', '   ');
      expect(ExerciseGuideService.noteFor('Bench Press 4×5'), '');
    });

    test('are cut to the maximum length', () async {
      await ExerciseGuideService.saveNote('Squat', 'x' * 500);
      expect(
        ExerciseGuideService.noteFor('Squat'),
        hasLength(ExerciseGuideService.maxNoteLength),
      );
    });

    test('read as empty before the app has opened its storage', () async {
      await Hive.close();
      expect(ExerciseGuideService.noteFor('Squat'), '');
      expect(ExerciseGuideService.guideFor({'name': 'Zercher Squat'}), isNull);
    });
  });

  test("wger's HTML keeps its paragraphs and list items", () {
    expect(
      ExerciseCacheService.stripHtml(
        '<p>Lie   down.</p><p>Press&nbsp;up &amp; down.</p>'
        '<ul><li>One</li><li>Two&#39;s</li></ul>',
      ),
      "Lie down.\nPress up & down.\nOne\nTwo's",
    );
  });
}
