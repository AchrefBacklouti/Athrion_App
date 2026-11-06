import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/Views/SharedWidgets/level_up_overlay.dart';
import 'package:main_build/data/achievement_service.dart';

void main() {
  testWidgets('level-up overlay plays through and closes on tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => LevelUpOverlay.show(
                  context,
                  // Level 4 → 5 crosses Rookie → Committed.
                  LevelUp(
                    from: 4,
                    to: LevelInfo.fromXp(LevelInfo.xpToReach(5)),
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('go'));
    // Step through the whole entrance animation frame by frame.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('LEVEL UP!'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Committed Athlete'), findsOneWidget);
    expect(find.text('New rank unlocked'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Keep going'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('LEVEL UP!'), findsNothing);
  });
}
