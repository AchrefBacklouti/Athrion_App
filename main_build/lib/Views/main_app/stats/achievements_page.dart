import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/data/achievement_service.dart';

// ─── Page ─────────────────────────────────────────────────────────────────────

class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key});

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  // Snapshot taken on open, so "NEW" tags stay visible while the page is
  // up even though they're marked seen right away.
  late List<AchievementStatus> _statuses = AchievementService.statuses();
  late LevelInfo _level = AchievementService.currentLevel();

  @override
  void initState() {
    super.initState();
    AchievementService.changes.addListener(_refresh);
    AchievementService.markAllSeen();
  }

  @override
  void dispose() {
    AchievementService.changes.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    final wasNew = {
      for (final s in _statuses)
        if (s.isNew) s.def.id,
    };
    setState(() {
      _statuses = [
        for (final s in AchievementService.statuses())
          AchievementStatus(
            def: s.def,
            progress: s.progress,
            unlockedAt: s.unlockedAt,
            isNew: s.isNew || wasNew.contains(s.def.id),
          ),
      ];
      _level = AchievementService.currentLevel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unlocked = _statuses.where((a) => a.isUnlocked).toList()
      ..sort((a, b) => b.unlockedAt!.compareTo(a.unlockedAt!));
    // Closest to unlocking first.
    final locked = _statuses.where((a) => !a.isUnlocked).toList()
      ..sort((a, b) => b.fraction.compareTo(a.fraction));

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/img/achieve.png', width: 24, height: 24),
            const SizedBox(width: 8),
            const Text('Achievements'),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            _buildSummaryBanner(context, unlocked.length, _statuses.length),
            const SizedBox(height: 20),
            if (unlocked.isNotEmpty) ...[
              _sectionLabel(context, 'Unlocked — ${unlocked.length}'),
              const SizedBox(height: 10),
              ...unlocked.map((a) => _AchievementTile(status: a)),
              const SizedBox(height: 20),
            ],
            if (locked.isNotEmpty) ...[
              _sectionLabel(context, 'Locked — ${locked.length}'),
              const SizedBox(height: 10),
              ...locked.map((a) => _AchievementTile(status: a)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBanner(BuildContext context, int unlocked, int total) {
    final c = context.colors;
    final progress = total == 0 ? 0.0 : unlocked / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$unlocked of $total unlocked',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: c.border,
                        valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${(progress * 100).round()}%',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Level ${_level.level} · ${_level.title}',
                style: TextStyle(
                  color: c.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${_level.totalXp} XP',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) => Text(
    text.toUpperCase(),
    style: TextStyle(
      color: context.colors.textMuted,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.8,
    ),
  );
}

// ─── Achievement tile ──────────────────────────────────────────────────────────

String _formatDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

class _AchievementTile extends StatelessWidget {
  final AchievementStatus status;
  const _AchievementTile({required this.status});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final achievement = status.def;
    final unlocked = status.isUnlocked;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(
            color: status.isNew ? c.accent : c.border,
            width: status.isNew ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            // Icon box
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: unlocked
                        ? achievement.iconColor.withValues(alpha: 0.14)
                        : c.surfaceRaised,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: unlocked
                          ? achievement.iconColor.withValues(alpha: 0.35)
                          : c.border,
                    ),
                  ),
                  child: Icon(
                    achievement.icon,
                    color: unlocked ? achievement.iconColor : c.textMuted,
                    size: 22,
                  ),
                ),
                if (!unlocked)
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: c.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.border),
                      ),
                      child: Icon(
                        Icons.lock_rounded,
                        color: c.textMuted,
                        size: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            // Text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          achievement.title,
                          style: TextStyle(
                            color: unlocked ? c.textPrimary : c.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (status.isNew) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'NEW',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    achievement.description,
                    style: TextStyle(
                      color: unlocked ? c.textSecondary : c.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (unlocked)
                    Text(
                      'Unlocked ${_formatDate(status.unlockedAt!)}',
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: status.fraction,
                              minHeight: 4,
                              backgroundColor: c.border,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                c.accent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          status.progressLabel,
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // XP chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: unlocked ? c.accentSoft : c.surfaceRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: unlocked ? Colors.transparent : c.border,
                ),
              ),
              child: Text(
                '+${achievement.xp} XP',
                style: TextStyle(
                  color: unlocked ? c.accent : c.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
