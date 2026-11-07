import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/user_profile.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/nutrition/nutrition_page_content.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/nutrition_targets.dart';

void main() {
  group('macroTargets', () {
    test('building muscle at 80 kg, 4 days a week', () {
      final t = macroTargets(
        weightKg: 80,
        goal: 'Build strength, Build more muscle',
        trainingDays: 4,
      );
      expect(t.protein, 160); // 2.0 g/kg
      expect(t.fat, 70); // 0.9 g/kg = 72 → 70
      expect(t.carbs, 360); // (4 + 0.5) g/kg
      expect(t.personalised, isTrue);
    });

    test('losing fat keeps protein high and trims carbs and fat', () {
      final t = macroTargets(weightKg: 80, goal: 'Lose fat', trainingDays: 3);
      expect(t.protein, 175); // 2.2 g/kg = 176
      expect(t.fat, 65); // 0.8 g/kg = 64
      expect(t.carbs, 160); // (3 − 1) g/kg
      expect(
        t.calories,
        lessThan(macroTargets(weightKg: 80, trainingDays: 3).calories),
      );
    });

    test('scales with bodyweight and converts lbs', () {
      final light = macroTargets(weightKg: 55, trainingDays: 3);
      final heavy = macroTargets(weightKg: 110, trainingDays: 3);
      expect(heavy.protein, greaterThan(light.protein * 1.9));

      final now = DateTime(2026);
      final inLbs = macroTargetsFor(
        UserProfile(
          userId: 'u',
          email: 'e',
          weight: 176,
          weightUnit: 'lbs',
          trainingDaysPerWeek: 3,
          createdAt: now,
          updatedAt: now,
        ),
      );
      expect(
        inLbs.protein,
        macroTargets(weightKg: 80, trainingDays: 3).protein,
      );
    });

    test('no bodyweight falls back to the defaults', () {
      expect(macroTargets(weightKg: null), same(MacroTargets.fallback));
      expect(macroTargetsFor(null).personalised, isFalse);
    });
  });

  group('Nutrition page', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('nutrition-');
      Hive.init(dir.path);
      await DailyTrackingService.init();
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    testWidgets('"Add To Meal Plan" logs the meal for today', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: NutritionPageContent()),
        ),
      );
      await tester.pump();

      final add = find.text('Add To Meal Plan').first;
      await tester.ensureVisible(add);
      await tester.runAsync(() async {
        await tester.tap(add);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();

      expect(DailyTrackingService.getTodayCalories(), 720);
      expect(
        find.textContaining('Mass Gainer Bowl added to today'),
        findsOneWidget,
      );
    });
  });
}
