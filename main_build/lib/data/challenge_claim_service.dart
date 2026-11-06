import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/daily_tracking_service.dart';

/// XP claimed from the athlete page's challenges. Each claim is stored as
/// {id, xp, day, claimedAt}; the total is part of the user's XP (see
/// `AchievementService.levelFor`).
///
/// One-time challenges can be claimed once ever, repeatable ones once per
/// tracking day.
class ChallengeClaimService {
  ChallengeClaimService._();

  static const String _boxName = 'xp_claims';

  /// Bumped after every claim.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void> init() async {
    await Hive.openBox<Map>(_boxName);
  }

  static Box<Map> get _box => Hive.box<Map>(_boxName);

  static String _today() {
    final d = DailyTrackingService.trackingDate;
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  /// Sum of all claimed XP.
  static int get totalXp => _box.values.fold<int>(
    0,
    (sum, c) => sum + ((c['xp'] as num?)?.toInt() ?? 0),
  );

  static bool isClaimed(String id, {required bool repeatable}) {
    final today = _today();
    return _box.values.any(
      (c) => c['id'] == id && (!repeatable || c['day'] == today),
    );
  }

  /// Stores the claim and returns true, or false if it isn't claimable
  /// right now (already claimed / already claimed today).
  static Future<bool> claim(
    String id, {
    required int xp,
    required bool repeatable,
  }) async {
    if (xp <= 0 || isClaimed(id, repeatable: repeatable)) return false;
    await _box.add({
      'id': id,
      'xp': xp,
      'day': _today(),
      'claimedAt': DateTime.now().toIso8601String(),
    });
    changes.value++;
    return true;
  }
}
