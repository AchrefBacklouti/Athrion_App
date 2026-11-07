import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/ai_chat_page.dart';
import 'package:main_build/data/chat_session_service.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ai-chat-');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  testWidgets(
    '"From Library" shows a built-in plan when Supabase is unavailable, '
    'with no AI call',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      // The chat saves to Hive after every step; run each step on the real
      // clock so those writes finish, then draw the result.
      Future<void> act(Future<void> Function() step) async {
        await tester.runAsync(() async {
          await step();
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      final session = (await tester.runAsync(
        ChatSessionService.createSession,
      ))!;
      await act(
        () => tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: AiChatPage(sessionId: session.id, goal: 'Build muscle'),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'generate me a workout');
      await act(() => tester.tap(find.byIcon(Icons.send_rounded)));
      await act(() => tester.tap(find.text('From Library')));

      expect(
        find.text("Here's a plan that fits your profile 💪"),
        findsOneWidget,
      );
      expect(find.text('Add Plan'), findsOneWidget);
      expect(find.textContaining('generating a custom plan'), findsNothing);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  testWidgets('bot replies show plan tags and markdown as formatted text', (
    tester,
  ) async {
    const reply =
        'Doing your cardio *after* lifting keeps energy for the heavy iron.\n'
        '\n'
        '### **Session A**\n'
        '[EX: Barbell Squat | 3 | 5]\n'
        '[EX: Rowing Machine Intervals | 6 | 1 min work / 1 min rest]\n'
        '- [EX: Incline Treadmill Walk | 1 | 15 mins]\n'
        '* Rest **90 s** between sets';
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BotMessageText(reply))),
    );

    final shown = tester
        .widget<RichText>(find.byType(RichText).first)
        .text
        .toPlainText();
    expect(shown, isNot(contains('[EX:')));
    expect(shown, isNot(contains('#')));
    expect(shown, isNot(contains('*')));
    expect(shown, contains('Session A'));
    expect(shown, contains('•  Barbell Squat   3 × 5'));
    expect(shown, contains('Rowing Machine Intervals   6 × 1 min work'));
    expect(shown, contains('•  Incline Treadmill Walk   15 mins'));
    expect(shown, contains('•  Rest 90 s between sets'));
    expect(shown, contains('cardio after lifting'));
  });
}
