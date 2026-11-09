import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/exercise_info_sheet.dart';
import 'package:main_build/data/exercise_guide_service.dart';
import 'package:main_build/data/gemini_client.dart';

void main() {
  late Directory dir;
  final realModel = ExerciseGuideService.callModel;

  setUp(() async {
    // Cached asset loads belong to the test that made them; start fresh.
    (rootBundle as CachingAssetBundle).clear();
    dir = await Directory.systemTemp.createTemp('exercise-sheet-');
    Hive.init(dir.path);
    await ExerciseGuideService.init();
  });

  // Hive is closed at the end of each test body (see closeHive): closing it
  // here, after the fake clock stops, would wait forever.
  tearDown(() async {
    ExerciseGuideService.callModel = realModel;
    await dir.delete(recursive: true);
  });

  // Hive writes are real I/O, but the code awaiting them runs in the test's
  // fake-async zone, so alternate real waits and pumps until [done].
  Future<void> flushUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 30 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(done(), isTrue, reason: 'background work did not finish');
  }

  Future<void> closeHive(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    Hive.close().then((_) => closed = true);
    await flushUntil(tester, () => closed);
  }

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the sheet shows the exercise, its sets and its guide', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: ExerciseInfoSheet(exercise: {'name': 'Bench Press 4×5'}),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('4×5'), findsOneWidget);
    expect(find.textContaining('Chest'), findsOneWidget);
    expect(find.text('How to do it'), findsOneWidget);
    expect(
      find.text(
        'Lie on the bench with your eyes under the bar and your feet flat '
        'on the floor.',
      ),
      findsOneWidget,
    );
    expect(find.text('Watch out for'), findsOneWidget);
    expect(find.text('Bouncing the bar off your chest.'), findsOneWidget);
    // Hand-written guides need no credit, and there's nothing to ask for.
    expect(find.text('Ask the coach'), findsNothing);
    expect(find.text('My notes'), findsOneWidget);
    await closeHive(tester);
  });

  testWidgets('with no guide, the coach writes one on request', (tester) async {
    ExerciseGuideService.callModel = (_) async => jsonEncode({
      'known': true,
      'steps': ['Do a.', 'Do b.', 'Do c.'],
      'avoid': ['Bad thing.'],
    });
    await show(
      tester,
      const ExerciseGuideSection(exercise: {'name': 'Zercher Carry'}),
    );
    expect(find.textContaining("There's no guide"), findsOneWidget);

    await tester.tap(find.text('Ask the coach'));
    await flushUntil(tester, () => find.text('Do a.').evaluate().isNotEmpty);

    expect(find.text('Bad thing.'), findsOneWidget);
    expect(find.textContaining('Written by Corely AI'), findsOneWidget);
    expect(find.text('Ask the coach'), findsNothing);
    await closeHive(tester);
  });

  testWidgets('a rejected key is explained, and the button stays', (
    tester,
  ) async {
    ExerciseGuideService.callModel = (_) async =>
        throw const GeminiHttpError(403);
    await show(
      tester,
      const ExerciseGuideSection(exercise: {'name': 'Zercher Carry'}),
    );

    await tester.tap(find.text('Ask the coach'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Gemini key was rejected'), findsOneWidget);
    expect(find.text('Ask the coach'), findsOneWidget);
    await closeHive(tester);
  });

  testWidgets('a note can be added, edited and deleted', (tester) async {
    await show(tester, const ExerciseNotes(name: 'Bench Press 4×5'));
    const placeholder = 'Add a note: seat height, grip, cues…';

    await tester.tap(find.text(placeholder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Seat on 4  ');
    await tester.tap(find.text('Save'));
    await flushUntil(
      tester,
      () => find.text('Seat on 4').evaluate().isNotEmpty,
    );
    expect(find.byType(AlertDialog), findsNothing);
    // The same exercise under another name shares the note.
    expect(ExerciseGuideService.noteFor('Barbell Bench Press'), 'Seat on 4');

    await tester.tap(find.text('Seat on 4'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await flushUntil(
      tester,
      () => find.text(placeholder).evaluate().isNotEmpty,
    );
    expect(ExerciseGuideService.noteFor('Bench Press'), '');
    await closeHive(tester);
  });
}
