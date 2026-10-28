import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Views/main_app/stats/recovery_check_in_page.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/recovery_ai_service.dart';

void main() {
  late Directory dir;
  final original = RecoveryAiService.callModel;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('check-in-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await MuscleRecoveryService.init();
  });

  tearDown(() async {
    RecoveryAiService.callModel = original;
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> trainBench() => MuscleRecoveryService.recordWorkout(
    exercises: [
      {'name': 'Bench Press'},
    ],
    inputs: {
      'Bench Press': {
        'set1_reps': '5',
        'set1_kg': '80',
        'set1_checked': 'true',
      },
    },
  );

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: RecoveryCheckInPage()));
  }

  testWidgets('explains when nothing is recovering', (tester) async {
    await pumpPage(tester);
    expect(find.textContaining('No muscles are recovering'), findsOneWidget);
  });

  testWidgets('sends the check-in and shows the verdict', (tester) async {
    await tester.runAsync(trainBench);
    String? prompt;
    RecoveryAiService.callModel = (p) async {
      prompt = p;
      return jsonEncode({
        'adjustments': [
          {
            'muscle': 'chest',
            'adjustment': -10,
            'reason': 'Your chest is still very sore.',
          },
        ],
      });
    };

    await pumpPage(tester);
    // Chest is the least recovered; rate it 4/5 sore.
    final chestRow = find.ancestor(
      of: find.textContaining('Chest ·'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: chestRow.first, matching: find.text('4')),
    );
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('Get recovery verdict'));
      // Let the async submit (Hive writes) finish in real time.
      for (var i = 0; i < 20 && prompt == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    final sent = jsonDecode(prompt!) as Map<String, dynamic>;
    final chest = (sent['muscles'] as List).firstWhere(
      (m) => m['muscle'] == 'chest',
    );
    expect(chest['reportedSoreness1to5'], 4);
    expect(sent['checkIn']['alcohol'], 'none');

    expect(find.text('Your recovery is updated'), findsOneWidget);
    expect(find.text('Your chest is still very sore.'), findsOneWidget);
    expect(find.textContaining('-10 pts'), findsOneWidget);
    expect(MuscleRecoveryService.checkedInToday, isTrue);
    expect(MuscleRecoveryService.stateOf(MuscleGroup.chest)!.aiAdjustment, -10);
  });

  testWidgets('keeps the form and reports failures', (tester) async {
    await tester.runAsync(trainBench);
    RecoveryAiService.callModel = (_) async => throw Exception('offline');

    await pumpPage(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Get recovery verdict'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.textContaining('Couldn\'t reach'), findsOneWidget);
    expect(find.text('Get recovery verdict'), findsOneWidget);
    expect(MuscleRecoveryService.checkedInToday, isFalse);
  });
}
