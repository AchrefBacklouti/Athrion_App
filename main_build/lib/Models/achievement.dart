import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Player stats — always derived from the stored workout history, never
// counted up, so they can't drift and new achievements apply retroactively.
// ─────────────────────────────────────────────────────────────────────────────
class UserStats {
  final int totalWorkouts;
  final int currentWorkoutStreak;
  final int bestWorkoutStreak;
  final double totalVolumeKg;

  /// Best estimated 1RM per lift key ('bench', 'squat', 'deadlift').
  final Map<String, double> bestOneRepMax;
  final int cardioSessions;

  /// Sessions finished before 7 AM.
  final int earlyBirdSessions;

  /// Bodyweight in kg from the profile, if known.
  final double? bodyweightKg;

  /// XP claimed from athlete-page challenges.
  final int claimedXp;

  const UserStats({
    this.totalWorkouts = 0,
    this.currentWorkoutStreak = 0,
    this.bestWorkoutStreak = 0,
    this.totalVolumeKg = 0,
    this.bestOneRepMax = const {},
    this.cardioSessions = 0,
    this.earlyBirdSessions = 0,
    this.bodyweightKg,
    this.claimedXp = 0,
  });

  static const int earlyBirdHour = 7;

  /// [days] as returned by `DailyTrackingService.getAllWorkoutDays`
  /// (each has `date`, `sessions` and `oneRepMaxes`). [today] is the
  /// tracking date, used for the current streak.
  factory UserStats.fromHistory(
    List<Map<String, dynamic>> days, {
    required DateTime today,
    double? bodyweightKg,
    int claimedXp = 0,
  }) {
    var workouts = 0;
    var volume = 0.0;
    var cardio = 0;
    var earlyBird = 0;
    final best = <String, double>{};
    final trainedDays = <DateTime>{};

    for (final day in days) {
      final date = day['date'] as DateTime;
      final sessions = (day['sessions'] as List?) ?? const [];
      var any = false;
      for (final s in sessions) {
        if (s is! Map) continue;
        any = true;
        workouts++;
        volume += (s['totalVolume'] as num?)?.toDouble() ?? 0;
        if (s['planCategory'] == 'cardio') cardio++;
        final at = DateTime.tryParse(s['completedAt']?.toString() ?? '');
        if (at != null && at.hour < earlyBirdHour) earlyBird++;
      }
      if (any) trainedDays.add(DateTime(date.year, date.month, date.day));

      final maxes = day['oneRepMaxes'];
      if (maxes is Map) {
        maxes.forEach((lift, value) {
          if (value is num && value > (best[lift.toString()] ?? 0)) {
            best[lift.toString()] = value.toDouble();
          }
        });
      }
    }

    // Streaks: consecutive calendar days with at least one workout.
    final sorted = trainedDays.toList()..sort();
    var bestStreak = 0;
    var run = 0;
    DateTime? previous;
    for (final d in sorted) {
      final consecutive =
          previous != null &&
          DateTime(previous.year, previous.month, previous.day + 1) == d;
      run = consecutive ? run + 1 : 1;
      bestStreak = math.max(bestStreak, run);
      previous = d;
    }
    // Still "current" if the last workout was today or yesterday.
    final t = DateTime(today.year, today.month, today.day);
    final yesterday = DateTime(t.year, t.month, t.day - 1);
    final current = previous != null && (previous == t || previous == yesterday)
        ? run
        : 0;

    return UserStats(
      totalWorkouts: workouts,
      currentWorkoutStreak: current,
      bestWorkoutStreak: bestStreak,
      totalVolumeKg: volume,
      bestOneRepMax: best,
      cardioSessions: cardio,
      earlyBirdSessions: earlyBird,
      bodyweightKg: bodyweightKg,
      claimedXp: claimedXp,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// XP & levels
// ─────────────────────────────────────────────────────────────────────────────
class LevelInfo {
  final int totalXp;
  final int level;

  /// XP earned inside the current level, and the size of that level.
  final int xpIntoLevel;
  final int xpForLevel;

  const LevelInfo._(
    this.totalXp,
    this.level,
    this.xpIntoLevel,
    this.xpForLevel,
  );

  /// XP per completed workout (achievements add their own XP on top).
  static const int xpPerWorkout = 50;

  /// Level n → n+1 costs 100 × n XP, so reaching level n takes
  /// 50 × n × (n − 1) XP in total (level 5 = 1,000 XP).
  static int xpToReach(int level) => 50 * level * (level - 1);

  factory LevelInfo.fromXp(int xp) {
    var level = 1;
    while (xpToReach(level + 1) <= xp) {
      level++;
    }
    return LevelInfo._(
      xp,
      level,
      xp - xpToReach(level),
      xpToReach(level + 1) - xpToReach(level),
    );
  }

  String get title => switch (level) {
    < 5 => 'Rookie Athlete',
    < 10 => 'Committed Athlete',
    < 20 => 'Seasoned Athlete',
    < 35 => 'Elite Athlete',
    _ => 'Legendary Athlete',
  };
}


// ─────────────────────────────────────────────────────────────────────────────
// Metrics — the only part that lives in code. Achievements are data (the
// Supabase `achievements` table) that point at one of these by name, so a
// new achievement on an existing metric needs no app update.
// ─────────────────────────────────────────────────────────────────────────────

/// What a metric can look at. XP and level include achievements unlocked so
/// far, so XP-based achievements can chain.
class AchievementContext {
  final UserStats stats;
  final LevelInfo level;
  const AchievementContext(this.stats, this.level);
}

typedef AchievementMetric = int Function(AchievementContext c);

int _liftKg(AchievementContext c, String lift) =>
    (c.stats.bestOneRepMax[lift] ?? 0).floor();

/// Best estimated 1RM as a % of [multiple] × bodyweight, capped at 100.
int _liftVsBodyweightPercent(
  AchievementContext c,
  String lift,
  double multiple,
) {
  final bw = c.stats.bodyweightKg;
  final best = c.stats.bestOneRepMax[lift];
  if (bw == null || bw <= 0 || best == null) return 0;
  return (best / (multiple * bw) * 100).floor().clamp(0, 100);
}

/// Metric names are stored in the database — never rename a shipped one.
final Map<String, AchievementMetric> kAchievementMetrics = {
  'total_workouts': (c) => c.stats.totalWorkouts,
  'best_streak': (c) => c.stats.bestWorkoutStreak,
  'current_streak': (c) => c.stats.currentWorkoutStreak,
  'total_volume_kg': (c) => c.stats.totalVolumeKg.floor(),
  'cardio_sessions': (c) => c.stats.cardioSessions,
  'early_bird_sessions': (c) => c.stats.earlyBirdSessions,
  'claimed_xp': (c) => c.stats.claimedXp,
  'total_xp': (c) => c.level.totalXp,
  'level': (c) => c.level.level,
  'bench_1rm_kg': (c) => _liftKg(c, 'bench'),
  'squat_1rm_kg': (c) => _liftKg(c, 'squat'),
  'deadlift_1rm_kg': (c) => _liftKg(c, 'deadlift'),
  // % of the way to lifting N × bodyweight (use target 100).
  'bench_1x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'bench', 1),
  'bench_1_5x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'bench', 1.5),
  'squat_1_5x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'squat', 1.5),
  'squat_2x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'squat', 2),
  'deadlift_2x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'deadlift', 2),
  'deadlift_2_5x_bw_pct': (c) => _liftVsBodyweightPercent(c, 'deadlift', 2.5),
};

/// Icon names usable in the `icon` column. Unknown names fall back to a
/// trophy, so a typo never hides an achievement.
const Map<String, IconData> kAchievementIcons = {
  'flag': Icons.flag_rounded,
  'bolt': Icons.bolt_rounded,
  'calendar': Icons.calendar_today_rounded,
  'dumbbell': Icons.fitness_center,
  'fire': Icons.local_fire_department_rounded,
  'arrow_up': Icons.arrow_upward_rounded,
  'trophy': Icons.emoji_events_rounded,
  'run': Icons.directions_run_rounded,
  'strength': Icons.sports_gymnastics,
  'sun': Icons.wb_sunny_rounded,
  'star': Icons.star_rounded,
  'medal': Icons.military_tech_rounded,
  'timer': Icons.timer_rounded,
  'heart': Icons.favorite_rounded,
  'rocket': Icons.rocket_launch_rounded,
  'crown': Icons.workspace_premium_rounded,
  'diamond': Icons.diamond_rounded,
  'target': Icons.track_changes_rounded,
};

// ─────────────────────────────────────────────────────────────────────────────
// Definitions
// ─────────────────────────────────────────────────────────────────────────────

class AchievementDef {
  /// Stable key stored with each unlock — never rename a shipped id.
  final String id;
  final String title;
  final String description;
  final String metric;
  final String iconName;
  final Color iconColor;
  final int xp;
  final int target;

  /// Show progress as a percentage instead of "n / target".
  final bool showAsPercent;
  final int sortOrder;

  /// Inactive achievements can't be unlocked any more and are hidden from
  /// users who don't have them, but still count for those who do.
  final bool active;

  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.metric,
    required this.iconName,
    required this.iconColor,
    required this.xp,
    required this.target,
    this.showAsPercent = false,
    this.sortOrder = 0,
    this.active = true,
  });

  IconData get icon => kAchievementIcons[iconName] ?? Icons.emoji_events_rounded;

  int progress(AchievementContext c) => kAchievementMetrics[metric]?.call(c) ?? 0;

  bool isMet(AchievementContext c) => progress(c) >= target;

  /// From a row of the `achievements` table (or the local cache of one).
  /// Returns null for rows this app version can't evaluate — e.g. a metric
  /// added in a newer release — so they're skipped instead of stuck at 0.
  static AchievementDef? fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    final metric = json['metric']?.toString();
    final target = (json['target'] as num?)?.toInt();
    if (id == null || metric == null || target == null || target <= 0) {
      return null;
    }
    if (!kAchievementMetrics.containsKey(metric)) return null;
    return AchievementDef(
      id: id,
      title: json['title']?.toString() ?? id,
      description: json['description']?.toString() ?? '',
      metric: metric,
      iconName: json['icon']?.toString() ?? 'trophy',
      iconColor: _parseHex(json['color']?.toString()),
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      target: target,
      showAsPercent: json['show_as_percent'] == true,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      active: json['active'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'metric': metric,
    'icon': iconName,
    'color':
        '#${(iconColor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    'xp': xp,
    'target': target,
    'show_as_percent': showAsPercent,
    'sort_order': sortOrder,
    'active': active,
  };

  static Color _parseHex(String? hex) {
    final value = int.tryParse(
      (hex ?? '').replaceFirst('#', '').padLeft(6, '0'),
      radix: 16,
    );
    return value == null ? const Color(0xFFF5C060) : Color(0xFF000000 | value);
  }
}

/// Built-in catalog: used until the first successful download from
/// Supabase, and when offline on a fresh install. Keep in sync with the
/// seed rows in supabase/migrations.
const List<AchievementDef> kDefaultAchievements = [
  AchievementDef(
    id: 'first_workout',
    title: 'First Step',
    description: 'Complete your very first workout',
    metric: 'total_workouts',
    iconName: 'flag',
    iconColor: Color(0xFF68c87a),
    xp: 100,
    target: 1,
    sortOrder: 10,
  ),
  AchievementDef(
    id: 'xp_starter',
    title: 'XP Starter',
    description: 'Earn your first 100 XP',
    metric: 'total_xp',
    iconName: 'bolt',
    iconColor: Color(0xFFf5c060),
    xp: 50,
    target: 100,
    sortOrder: 20,
  ),
  AchievementDef(
    id: 'streak_7',
    title: 'Consistency',
    description: 'Work out 7 days in a row',
    metric: 'best_streak',
    iconName: 'calendar',
    iconColor: Color(0xFF81b4f5),
    xp: 300,
    target: 7,
    sortOrder: 30,
  ),
  AchievementDef(
    id: 'workouts_100',
    title: 'Century Club',
    description: 'Complete 100 workouts total',
    metric: 'total_workouts',
    iconName: 'dumbbell',
    iconColor: Color(0xFF2979FF),
    xp: 500,
    target: 100,
    sortOrder: 40,
  ),
  AchievementDef(
    id: 'streak_30',
    title: 'Iron Will',
    description: 'Maintain a 30-day workout streak',
    metric: 'best_streak',
    iconName: 'fire',
    iconColor: Color(0xFFf0a050),
    xp: 1000,
    target: 30,
    sortOrder: 50,
  ),
  AchievementDef(
    id: 'level_5',
    title: 'Level Up',
    description: 'Reach Level 5',
    metric: 'level',
    iconName: 'arrow_up',
    iconColor: Color(0xFF68c87a),
    xp: 250,
    target: 5,
    sortOrder: 60,
  ),
  AchievementDef(
    id: 'xp_10000',
    title: 'XP King',
    description: 'Earn 10,000 XP in total',
    metric: 'total_xp',
    iconName: 'trophy',
    iconColor: Color(0xFFf5c060),
    xp: 2000,
    target: 10000,
    sortOrder: 70,
  ),
  AchievementDef(
    id: 'cardio_50',
    title: 'Cardio Beast',
    description: 'Complete 50 cardio sessions',
    metric: 'cardio_sessions',
    iconName: 'run',
    iconColor: Color(0xFF81b4f5),
    xp: 400,
    target: 50,
    sortOrder: 80,
  ),
  AchievementDef(
    id: 'deadlift_2x_bw',
    title: 'Strength Legend',
    description: 'Deadlift twice your bodyweight (estimated 1RM)',
    metric: 'deadlift_2x_bw_pct',
    iconName: 'strength',
    iconColor: Color(0xFF2979FF),
    xp: 750,
    target: 100,
    showAsPercent: true,
    sortOrder: 90,
  ),
  AchievementDef(
    id: 'early_bird',
    title: 'Early Bird',
    description: 'Finish a workout before 7 AM',
    metric: 'early_bird_sessions',
    iconName: 'sun',
    iconColor: Color(0xFFf0a050),
    xp: 150,
    target: 1,
    sortOrder: 100,
  ),
];
