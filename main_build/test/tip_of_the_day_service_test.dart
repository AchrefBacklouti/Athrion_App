import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/tip_of_the_day_service.dart';

/// Moves the app clock one day forward (reset in tearDown).
void nextDay() {
  final shifted = DailyTrackingService.clock().add(const Duration(days: 1));
  DailyTrackingService.clock = () => shifted;
}

void main() {
  late Directory dir;
  final original = TipOfTheDayService.callModel;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('tip-');
    Hive.init(dir.path);
    await DailyTrackingService.init();
    await MuscleRecoveryService.init();
    await TipOfTheDayService.init();
  });

  tearDown(() async {
    DailyTrackingService.clock = DateTime.now;
    TipOfTheDayService.callModel = original;
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('generates once per day and caches it', () async {
    var calls = 0;
    TipOfTheDayService.callModel = (_) async {
      calls++;
      return jsonEncode({'tip': 'Go heavy on squats today.'});
    };

    // Concurrent requests share one call.
    final results = await Future.wait([
      TipOfTheDayService.tipForToday(),
      TipOfTheDayService.tipForToday(),
    ]);
    expect(results, ['Go heavy on squats today.', 'Go heavy on squats today.']);
    expect(await TipOfTheDayService.tipForToday(), 'Go heavy on squats today.');
    expect(TipOfTheDayService.cachedTip(), 'Go heavy on squats today.');
    expect(calls, 1);

    // Next day → new tip.
    nextDay();
    TipOfTheDayService.callModel = (_) async {
      calls++;
      return jsonEncode({'tip': 'Rest day: take a long walk.'});
    };
    expect(
      await TipOfTheDayService.tipForToday(),
      'Rest day: take a long walk.',
    );
    expect(calls, 2);
  });

  test('falls back without caching when the AI fails', () async {
    TipOfTheDayService.callModel = (_) async => throw Exception('offline');
    final tip = await TipOfTheDayService.tipForToday();
    expect(TipOfTheDayService.fallbackTips, contains(tip));
    expect(TipOfTheDayService.cachedTip(), isNull);

    // Retried on the next request.
    TipOfTheDayService.callModel = (_) async =>
        jsonEncode({'tip': 'Back online.'});
    expect(await TipOfTheDayService.tipForToday(), 'Back online.');
  });

  test('parseTip tidies and limits the text', () {
    expect(
      TipOfTheDayService.parseTip('{"tip": "  Hello\\n world  "}'),
      'Hello world',
    );
    expect(TipOfTheDayService.parseTip('{"tip": "\\"Quoted.\\""}'), 'Quoted.');
    expect(TipOfTheDayService.parseTip('{"tip": "   "}'), isNull);
    expect(TipOfTheDayService.parseTip('{"other": "x"}'), isNull);

    final long = 'First sentence is fine. ${'word ' * 80}';
    final cut = TipOfTheDayService.parseTip(jsonEncode({'tip': long}))!;
    expect(cut, 'First sentence is fine.');
    final noStop = TipOfTheDayService.parseTip(jsonEncode({'tip': 'x' * 400}))!;
    expect(noStop.length, lessThanOrEqualTo(TipOfTheDayService.maxLength + 1));
    expect(noStop.endsWith('…'), isTrue);
  });

  test('prompt includes the user\'s recent training and recovery', () async {
    await DailyTrackingService.recordWorkout(
      planTitle: 'PPL',
      dayName: 'Push',
      durationSeconds: 3600,
      inputs: {
        'Bench Press': {
          'set1_kg': '100',
          'set1_reps': '1',
          'set1_checked': 'true',
        },
      },
    );
    await MuscleRecoveryService.recordWorkout(
      exercises: [
        {'name': 'Bench Press'},
      ],
      inputs: {
        'Bench Press': {'set1_reps': '1', 'set1_checked': 'true'},
      },
    );

    final prompt = jsonDecode(TipOfTheDayService.buildPrompt());
    final workout = (prompt['workoutsLast7Days'] as List).single;
    expect(workout['plan'], 'PPL');
    expect(workout['minutes'], 60);
    expect(workout['exercises'], ['Bench Press']);
    expect(prompt['estimatedOneRepMaxesKg'], {'bench': 100});
    expect(
      (prompt['musclesStillRecovering'] as List).map((m) => m['muscle']),
      contains('Chest'),
    );
  });

  test('fallback tip rotates by day', () {
    final a = TipOfTheDayService.fallbackTip(day: DateTime(2026, 3, 1));
    final b = TipOfTheDayService.fallbackTip(day: DateTime(2026, 3, 2));
    expect(a, isNot(b));
    expect(TipOfTheDayService.fallbackTip(day: DateTime(2026, 3, 1)), a);
  });
}
