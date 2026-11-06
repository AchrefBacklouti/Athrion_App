import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One achievement with the user's progress on it.
class AchievementStatus {
  final AchievementDef def;
  final int progress;
  final DateTime? unlockedAt;

  /// Unlocked but not yet viewed on the achievements page.
  final bool isNew;

  const AchievementStatus({
    required this.def,
    required this.progress,
    required this.unlockedAt,
    required this.isNew,
  });

  bool get isUnlocked => unlockedAt != null;
  double get fraction => (progress / def.target).clamp(0.0, 1.0);

  String get progressLabel => def.showAsPercent
      ? '${(fraction * 100).floor()}%'
      : '${progress.clamp(0, def.target)} / ${def.target}';
}

/// Unlocks are the only stored state (`achievements` box: id →
/// {unlockedAt, seen}). Progress, XP and level are derived from the
/// workout history each time, and unlocks are re-checked after every
/// recorded workout and profile change.
class AchievementService {
  AchievementService._();

  static const String _boxName = 'achievements';
  static const String _catalogBoxName = 'achievement_catalog';
  static const String _catalogKey = 'rows';

  /// Bumped whenever unlocks or progress may have changed.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  /// Achievements unlocked by something the user just did (a workout),
  /// for a "you unlocked…" message. Not emitted for the silent catch-up
  /// check at startup.
  static final StreamController<List<AchievementDef>> _unlocked =
      StreamController<List<AchievementDef>>.broadcast();
  static Stream<List<AchievementDef>> get unlockedStream => _unlocked.stream;

  /// Fires when something the user just did pushes them to a higher level
  /// (carries the new level). Silent for startup catch-up and profile edits.
  static final StreamController<LevelUp> _levelUps =
      StreamController<LevelUp>.broadcast();
  static Stream<LevelUp> get levelUpStream => _levelUps.stream;

  static const String _levelBoxName = 'level_progress';
  static const String _lastLevelKey = 'last_level';

  static Future<void>? _running;
  static bool _listening = false;

  static Box<Map> get _box => Hive.box<Map>(_boxName);

  // ── Catalog ────────────────────────────────────────────────────

  /// Every achievement this app version can evaluate: the last download
  /// from Supabase, or the built-in list before the first one.
  static List<AchievementDef> catalog = kDefaultAchievements;

  static AchievementDef? byId(String id) {
    for (final a in catalog) {
      if (a.id == id) return a;
    }
    return null;
  }

  static void _loadCachedCatalog() {
    final raw = Hive.box(_catalogBoxName).get(_catalogKey);
    if (raw is! List) return;
    final defs = _parseRows(raw);
    if (defs.isNotEmpty) catalog = defs;
  }

  static List<AchievementDef> _parseRows(List rows) {
    final defs = [
      for (final row in rows)
        if (row is Map) AchievementDef.fromJson(Map<String, dynamic>.from(row)),
    ].whereType<AchievementDef>().toList();
    defs.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return defs;
  }

  /// Downloads the shared catalog. Keeps the current one when offline or
  /// before the table exists, so this never breaks the page.
  static Future<void> refreshCatalog() async {
    try {
      final rows = await Supabase.instance.client
          .from('achievements')
          .select()
          .order('sort_order');
      final defs = _parseRows(rows);
      if (defs.isEmpty) return;
      catalog = defs;
      await Hive.box(
        _catalogBoxName,
      ).put(_catalogKey, [for (final d in defs) d.toJson()]);
      // New rows apply to existing history straight away.
      await evaluate(announce: false);
    } catch (e) {
      debugPrint('AchievementService.refreshCatalog: $e');
    }
  }

  static Future<void> init() async {
    await Hive.openBox<Map>(_boxName);
    await Hive.openBox(_catalogBoxName);
    await Hive.openBox(_levelBoxName);
    _loadCachedCatalog();
    // Catch up silently: existing history unlocks achievements retroactively.
    await evaluate(announce: false);
    if (!_listening) {
      _listening = true;
      DailyTrackingService.workoutsChanged.addListener(_onWorkout);
      ChallengeClaimService.changes.addListener(_onWorkout);
      UserProvider.instance.addListener(_onProfile);
    }
    unawaited(refreshCatalog());
  }

  // Workouts and claimed challenges add XP and can unlock achievements.
  static void _onWorkout() => evaluate();
  static void _onProfile() => evaluate(announce: false);

  // ── Reads ──────────────────────────────────────────────────────

  static UserStats currentStats() {
    final profile = UserProvider.instance.userProfile;
    final weight = profile?.weight;
    final bodyweightKg = weight == null
        ? null
        : profile?.weightUnit == 'lbs'
        ? weight / 2.2046
        : weight;
    return UserStats.fromHistory(
      DailyTrackingService.getAllWorkoutDays(),
      today: DailyTrackingService.trackingDate,
      bodyweightKg: bodyweightKg,
      claimedXp: ChallengeClaimService.totalXp,
    );
  }

  static Set<String> get unlockedIds => _box.keys
      .map((k) => k.toString())
      .where((id) => byId(id) != null)
      .toSet();

  /// Workout XP, claimed challenge XP, and the XP of every unlocked
  /// achievement.
  static LevelInfo levelFor(UserStats stats, Set<String> unlocked) {
    var xp = stats.totalWorkouts * LevelInfo.xpPerWorkout + stats.claimedXp;
    for (final id in unlocked) {
      xp += byId(id)?.xp ?? 0;
    }
    return LevelInfo.fromXp(xp);
  }

  static LevelInfo currentLevel() => levelFor(currentStats(), unlockedIds);

  static List<AchievementStatus> statuses() {
    final stats = currentStats();
    final unlocked = unlockedIds;
    final context = AchievementContext(stats, levelFor(stats, unlocked));
    return [
      for (final def in catalog)
        if (def.active || _box.containsKey(def.id))
          () {
            final raw = _box.get(def.id);
            return AchievementStatus(
              def: def,
              progress: def.progress(context),
              unlockedAt: DateTime.tryParse(
                raw?['unlockedAt']?.toString() ?? '',
              ),
              isNew: raw != null && raw['seen'] != true,
            );
          }(),
    ];
  }

  // ── Unlocking ──────────────────────────────────────────────────

  /// Which locked achievements [stats] now meets. Repeats until nothing
  /// changes, since unlocking adds XP that can unlock XP/level ones.
  @visibleForTesting
  static List<AchievementDef> newlyMet(UserStats stats, Set<String> unlocked) {
    final have = {...unlocked};
    final found = <AchievementDef>[];
    while (true) {
      final context = AchievementContext(stats, levelFor(stats, have));
      final next = [
        for (final def in catalog)
          if (def.active && !have.contains(def.id) && def.isMet(context)) def,
      ];
      if (next.isEmpty) return found;
      for (final def in next) {
        have.add(def.id);
        found.add(def);
      }
    }
  }

  /// Checks for new unlocks and stores them. Runs one at a time.
  static Future<List<AchievementDef>> evaluate({bool announce = true}) {
    final previous = _running ?? Future<void>.value();
    final result = previous.then((_) => _evaluate(announce));
    _running = result.then((_) {}, onError: (_) {});
    return result;
  }

  static Future<List<AchievementDef>> _evaluate(bool announce) async {
    final found = newlyMet(currentStats(), unlockedIds);
    final now = DateTime.now().toIso8601String();
    for (final def in found) {
      await _box.put(def.id, {'unlockedAt': now, 'seen': false});
    }
    changes.value++;
    if (announce && found.isNotEmpty) _unlocked.add(found);
    await _checkLevelUp(announce);
    return found;
  }

  /// Compares the level with the last one seen and stores the new one.
  /// The first check ever only records the level, so existing users don't
  /// get a celebration for levels they already had.
  static Future<void> _checkLevelUp(bool announce) async {
    final box = Hive.box(_levelBoxName);
    final level = currentLevel();
    final previous = box.get(_lastLevelKey);
    if (previous == level.level) return;
    await box.put(_lastLevelKey, level.level);
    if (announce && previous is int && level.level > previous) {
      _levelUps.add(LevelUp(from: previous, to: level));
    }
  }

  /// Removes unlocks that the current workout history no longer earns.
  /// Only used after deleting sample data left by development builds;
  /// normally an unlock is kept for good. Retired (inactive) achievements
  /// are never touched. Silent: the stored level just follows.
  static Future<void> revokeUnearned() async {
    final earned = {
      for (final def in newlyMet(currentStats(), const {})) def.id,
    };
    final revoke = [
      for (final id in unlockedIds)
        if ((byId(id)?.active ?? false) && !earned.contains(id)) id,
    ];
    if (revoke.isNotEmpty) await _box.deleteAll(revoke);
    await Hive.box(_levelBoxName).put(_lastLevelKey, currentLevel().level);
    changes.value++;
  }

  /// Clears the "new" markers (call when the achievements page is shown).
  static Future<void> markAllSeen() async {
    var changed = false;
    for (final key in _box.keys.toList()) {
      final raw = _box.get(key);
      if (raw == null || raw['seen'] == true) continue;
      await _box.put(key, {...Map<String, dynamic>.from(raw), 'seen': true});
      changed = true;
    }
    if (changed) changes.value++;
  }
}

/// A level-up event: [from] the old level number [to] the new level.
class LevelUp {
  final int from;
  final LevelInfo to;
  const LevelUp({required this.from, required this.to});

  int get levelsGained => to.level - from;

  /// True when the rank title changed too (e.g. Rookie → Committed).
  bool get newRank =>
      LevelInfo.fromXp(LevelInfo.xpToReach(from)).title != to.title;
}
