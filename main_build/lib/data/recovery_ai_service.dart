import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/gemini_client.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';

enum AlcoholLevel { none, light, heavy }

/// What the user reports about their day. Every field is optional.
class RecoveryCheckIn {
  final double? sleepHours;
  final AlcoholLevel? alcohol;

  /// 1 (relaxed) – 5 (very stressed).
  final int? stress;

  /// 1 (no soreness) – 5 (very sore), per muscle.
  final Map<MuscleGroup, int> soreness;
  final String? notes;

  const RecoveryCheckIn({
    this.sleepHours,
    this.alcohol,
    this.stress,
    this.soreness = const {},
    this.notes,
  });
}

class RecoveryAdjustment {
  final MuscleGroup muscle;
  final double points;
  final String reason;
  const RecoveryAdjustment(this.muscle, this.points, this.reason);
}

/// Asks Gemini to nudge the calculated recovery of each trained muscle by
/// at most ±20 points, based on the user's check-in, nutrition and profile.
/// The base recovery stays deterministic; the AI only adjusts it.
class RecoveryAiService {
  RecoveryAiService._();

  static const String _systemPrompt =
      'You are a strength-training recovery assistant. For each trained '
      'muscle you receive a calculated base recovery percentage (from time '
      'since training, volume and RPE). Adjust it using the user\'s sleep, '
      'alcohol, stress, soreness, nutrition and profile. Each adjustment is '
      'an integer from -20 to 20 points: negative slows recovery (poor '
      'sleep, alcohol, high stress, low calories or protein, high reported '
      'soreness), positive speeds it up (good sleep, no soreness, eating '
      'well). Use 0 when there is no evidence either way. Only return '
      'muscles from the list you were given. Keep each reason under 15 '
      'words and address the user directly.';

  /// Sends the prompt and returns the model's JSON text. Swappable in tests.
  @visibleForTesting
  static Future<String> Function(String prompt) callModel = _callGemini;

  /// Runs the check-in through Gemini and stores the adjustments.
  /// Returns what was applied.
  static Future<List<RecoveryAdjustment>> adjust(
    RecoveryCheckIn checkIn,
  ) async {
    final states = MuscleRecoveryService.allStates();
    if (states.isEmpty) return const [];

    final reply = await callModel(buildPrompt(checkIn, states));
    final adjustments = parseAdjustments(reply, allowed: states.keys.toSet());
    for (final a in adjustments) {
      await MuscleRecoveryService.setAiAdjustment(
        a.muscle,
        a.points,
        reason: a.reason,
      );
    }
    await MuscleRecoveryService.markCheckedIn();
    return adjustments;
  }

  @visibleForTesting
  static String buildPrompt(
    RecoveryCheckIn checkIn,
    Map<MuscleGroup, MuscleRecoveryState> states,
  ) {
    final now = MuscleRecoveryService.currentTime();
    final profile = UserProvider.instance.userProfile;
    final muscles = [
      for (final s in states.values)
        {
          'muscle': s.muscle.name,
          'baseRecoveryPercent': s.baseRecovery.round(),
          'hoursSinceTraining': now.difference(s.lastTrainedAt).inHours,
          'weightedSets': s.lastSessionSets,
          'averageRpe': s.averageRpe,
          'reportedSoreness1to5': checkIn.soreness[s.muscle],
        },
    ];
    return jsonEncode({
      'muscles': muscles,
      'checkIn': {
        'sleepHours': checkIn.sleepHours,
        'alcohol': checkIn.alcohol?.name,
        'stress1to5': checkIn.stress,
        'notes': checkIn.notes,
      },
      'nutrition': {
        'caloriesToday': DailyTrackingService.getTodayCalories().round(),
      },
      'profile': {
        'age': profile?.age,
        'gender': profile?.gender,
        'bodyweight': profile?.weight,
        'weightUnit': profile?.weightUnit,
        'goal': profile?.goal,
      },
    });
  }

  /// Parses the model's JSON. Drops unknown or untrained muscles and clamps
  /// every adjustment to ±[MuscleRecoveryService.maxAiAdjustment].
  @visibleForTesting
  static List<RecoveryAdjustment> parseAdjustments(
    String reply, {
    required Set<MuscleGroup> allowed,
  }) {
    final decoded = jsonDecode(reply);
    final list = decoded is Map ? decoded['adjustments'] : null;
    if (list is! List) return const [];

    const max = MuscleRecoveryService.maxAiAdjustment;
    final result = <MuscleGroup, RecoveryAdjustment>{};
    for (final item in list) {
      if (item is! Map) continue;
      final muscle = MuscleGroup.byName(item['muscle']?.toString() ?? '');
      final points = item['adjustment'];
      if (muscle == null || !allowed.contains(muscle) || points is! num) {
        continue;
      }
      result[muscle] = RecoveryAdjustment(
        muscle,
        points.toDouble().clamp(-max, max),
        item['reason']?.toString() ?? '',
      );
    }
    return result.values.toList();
  }

  static Future<String> _callGemini(String prompt) => GeminiClient.generateJson(
    system: _systemPrompt,
    prompt: prompt,
    responseSchema: {
      'type': 'OBJECT',
      'properties': {
        'adjustments': {
          'type': 'ARRAY',
          'items': {
            'type': 'OBJECT',
            'properties': {
              'muscle': {
                'type': 'STRING',
                'enum': [for (final m in MuscleGroup.values) m.name],
              },
              'adjustment': {'type': 'INTEGER'},
              'reason': {'type': 'STRING'},
            },
            'required': ['muscle', 'adjustment', 'reason'],
          },
        },
      },
      'required': ['adjustments'],
    },
  );
}
