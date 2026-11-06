import 'package:flutter/material.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/step_counter_service.dart';
import 'package:main_build/data/tip_of_the_day_service.dart';
import 'package:main_build/data/local_plan_service.dart';
import 'package:main_build/data/weekly_schedule.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/Views/main_app/stats/athlete_page.dart';

CorelyColors _palette(BuildContext context) {
  final theme = Theme.of(context);
  return theme.extension<CorelyColors>() ??
      (theme.brightness == Brightness.dark
          ? AppTheme.darkColors
          : AppTheme.lightColors);
}

//////////////////////////////////////////////////////
// PAGE 1 — HOME PAGE CONTENT
//////////////////////////////////////////////////////
class HomePageContent extends StatelessWidget {
  const HomePageContent({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: UserProvider.instance,
      builder: (context, _) {
        final profile = UserProvider.instance.userProfile;
        final displayName = profile?.fullName.isNotEmpty == true
            ? profile!.fullName
            : 'User';
        final focusText = profile?.goal ?? 'Set your goal in profile';

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              _GreetingText(name: displayName),
              const SizedBox(height: 20),
              _StreakAndFocusRow(focusText: focusText),
              const SizedBox(height: 20),
              const _SectionLabel('Daily Steps'),
              const SizedBox(height: 10),
              const DailyStepsSection(),
              const SizedBox(height: 20),
              const _SectionLabel('Achievements'),
              const SizedBox(height: 10),
              const _AchievementsSection(),
              const SizedBox(height: 20),
              const _TipOfTheDayCard(),
              const SizedBox(height: 20),
              const _SectionLabel('This Week'),
              const SizedBox(height: 10),
              const _WeekScheduleCard(),
              const SizedBox(height: 80),
            ],
          ),
        );
      },
    );
  }
}

class DailyStepsSection extends StatelessWidget {
  const DailyStepsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StepTrackingStatus>(
      valueListenable: StepCounterService.status,
      builder: (context, status, _) => ValueListenableBuilder<int?>(
        valueListenable: StepCounterService.todaySteps,
        builder: (context, steps, _) => StepsCard(
          steps: steps,
          goal: StepCounterService.dailyGoal,
          status: status,
        ),
      ),
    );
  }
}

// ─── Section Label ────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: palette.textMuted,
        letterSpacing: 1.8,
      ),
    );
  }
}

// ─── Greeting ─────────────────────────────────────────────────────────────────
class _GreetingText extends StatelessWidget {
  const _GreetingText({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Good morning,',
          style: TextStyle(
            color: palette.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w300,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$name 💪',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "Ready to crush today's goals?",
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w300,
          ),
        ),
      ],
    );
  }
}

// ─── Streak + Focus Card ──────────────────────────────────────────────────────
class _StreakAndFocusRow extends StatelessWidget {
  const _StreakAndFocusRow({required this.focusText});

  final String focusText;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surfaceRaised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CURRENT STREAK',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<int>(
                  valueListenable: DailyTrackingService.currentStreakListenable,
                  builder: (context, streak, _) => Text(
                    '$streak ${streak == 1 ? 'day' : 'days'}',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surfaceRaised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FOCUS',
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  focusText,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Steps Card ───────────────────────────────────────────────────────────────
class StepsCard extends StatefulWidget {
  final int? steps;
  final int goal;
  final StepTrackingStatus status;

  const StepsCard({
    super.key,
    required this.steps,
    this.goal = 10000,
    this.status = StepTrackingStatus.tracking,
  });

  @override
  State<StepsCard> createState() => _StepsCardState();
}

class _StepsCardState extends State<StepsCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _currentProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _setupAnimation();
  }

  @override
  void didUpdateWidget(covariant StepsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.steps != widget.steps || oldWidget.goal != widget.goal) {
      _setupAnimation();
    }
  }

  void _setupAnimation() {
    final steps = widget.steps ?? 0;
    final target = (steps / widget.goal).clamp(0.0, 1.0);
    _animation = Tween<double>(
      begin: _currentProgress,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _currentProgress = target;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Daily Steps',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                widget.steps == null
                    ? 'No step data yet'
                    : '${widget.steps} / ${widget.goal}',
                style: TextStyle(color: palette.textMuted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _animation,
            builder: (context, _) => _buildRing(context, _animation.value),
          ),
          const SizedBox(height: 16),
          Text(
            _message,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.textSecondary, fontSize: 13),
          ),
          if (widget.status == StepTrackingStatus.denied) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: StepCounterService.start,
                  child: const Text('Try again'),
                ),
                TextButton(
                  onPressed: StepCounterService.openSettings,
                  child: const Text('Open settings'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String get _message {
    switch (widget.status) {
      case StepTrackingStatus.denied:
        return 'Allow physical activity access to count your steps.';
      case StepTrackingStatus.unavailable:
        return "This device doesn't have a step sensor.";
      case StepTrackingStatus.starting:
      case StepTrackingStatus.tracking:
        if (widget.steps == null) return 'Start walking — steps show up here.';
        if (widget.steps! >= widget.goal) return 'Goal reached — nice work! 🎉';
        return 'Stay moving to reach your goal!';
    }
  }

  Widget _buildRing(BuildContext context, double progress) {
    final palette = _palette(context);
    final stepsDone = (progress * widget.goal).round();

    return Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          height: 128,
          width: 128,
          child: CircularProgressIndicator(
            value: progress,
            strokeWidth: 10,
            backgroundColor: palette.border,
            valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
            strokeCap: StrokeCap.round,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${(progress * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$stepsDone steps',
              style: TextStyle(color: palette.textMuted, fontSize: 13),
            ),
          ],
        ),
      ],
    );
  }
}

// ─── Achievements ─────────────────────────────────────────────────────────────
// Level, unlock count, latest unlocks and the closest locked achievement.
// Tap to open the full list.
class _AchievementsSection extends StatefulWidget {
  const _AchievementsSection();

  @override
  State<_AchievementsSection> createState() => _AchievementsSectionState();
}

class _AchievementsSectionState extends State<_AchievementsSection> {
  @override
  void initState() {
    super.initState();
    AchievementService.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    AchievementService.changes.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final statuses = AchievementService.statuses();
    final level = AchievementService.currentLevel();
    final unlocked = statuses.where((s) => s.isUnlocked).toList()
      ..sort((a, b) => b.unlockedAt!.compareTo(a.unlockedAt!));
    final newCount = statuses.where((s) => s.isNew).length;
    final locked = statuses.where((s) => !s.isUnlocked).toList()
      ..sort((a, b) => b.fraction.compareTo(a.fraction));
    final next = locked.isEmpty ? null : locked.first;

    return GestureDetector(
      // Same page as the Hunter Status card on the stats tab.
      onTap: () => openAthleteProfile(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Level ${level.level}',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    level.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ),
                if (newCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$newCount new',
                      style: TextStyle(
                        color: palette.background,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: palette.textMuted, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: level.xpIntoLevel / level.xpForLevel,
                minHeight: 6,
                backgroundColor: palette.border,
                valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${level.xpIntoLevel} / ${level.xpForLevel} XP to level '
              '${level.level + 1} · ${unlocked.length} of '
              '${statuses.length} achievements',
              style: TextStyle(color: palette.textMuted, fontSize: 11),
            ),
            if (unlocked.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final s in unlocked.take(5))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Tooltip(
                        message: s.def.title,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: s.def.iconColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: s.def.iconColor.withValues(
                                alpha: s.isNew ? 0.9 : 0.35,
                              ),
                            ),
                          ),
                          child: Icon(
                            s.def.icon,
                            color: s.def.iconColor,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (next != null) ...[
              const SizedBox(height: 12),
              Text(
                'Next: ${next.def.title} · ${next.progressLabel}',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                next.def.description,
                style: TextStyle(color: palette.textMuted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Tip of the Day ───────────────────────────────────────────────────────────
// Generated by AI once per tracking day (see TipOfTheDayService). The home
// tree is rebuilt when the simulated day advances, so initState is enough.
class _TipOfTheDayCard extends StatefulWidget {
  const _TipOfTheDayCard();

  @override
  State<_TipOfTheDayCard> createState() => _TipOfTheDayCardState();
}

class _TipOfTheDayCardState extends State<_TipOfTheDayCard> {
  // Shown immediately if today's tip is already cached.
  String? _tip = TipOfTheDayService.cachedTip();

  @override
  void initState() {
    super.initState();
    if (_tip == null) {
      TipOfTheDayService.tipForToday().then((tip) {
        if (mounted) setState(() => _tip = tip);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final tip = _tip;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text('💡', style: TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TIP OF THE DAY',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    tip ?? 'Putting together today\'s tip…',
                    key: ValueKey(tip),
                    style: TextStyle(
                      color: tip == null
                          ? palette.textMuted
                          : palette.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                      fontStyle: tip == null
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── This Week ────────────────────────────────────────────────────────────────
// Mon–Sun strip from the user's current plan (the one trained most recently,
// else the newest saved). Tap a day to see what's scheduled.
class _WeekScheduleCard extends StatefulWidget {
  const _WeekScheduleCard();

  @override
  State<_WeekScheduleCard> createState() => _WeekScheduleCardState();
}

class _WeekScheduleCardState extends State<_WeekScheduleCard> {
  // Index 0–6 (Mon–Sun) of the day shown below the strip; null = today.
  int? _selected;

  @override
  void initState() {
    super.initState();
    LocalPlanService.plansChanged.addListener(_refresh);
    DailyTrackingService.workoutsChanged.addListener(_refresh);
  }

  @override
  void dispose() {
    LocalPlanService.plansChanged.removeListener(_refresh);
    DailyTrackingService.workoutsChanged.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final week = WeeklySchedule.build(
      plans: LocalPlanService.customPlans,
      workoutDays: DailyTrackingService.getWorkoutDays(days: 60),
      today: DailyTrackingService.trackingDate,
    );
    final selectedIndex =
        _selected ?? week.days.indexWhere((d) => d.isToday).clamp(0, 6);
    final selected = week.days[selectedIndex];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (week.plans.isNotEmpty) ...[
            Text(
              week.plans.length == 1
                  ? week.plans.single.title
                  : '${week.plans.length} plans this week',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _WeekDayChip(
                    day: week.days[i],
                    selected: i == selectedIndex,
                    onTap: () => setState(() => _selected = i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 12),
          if (week.plans.isEmpty)
            Text(
              'Create a workout plan and pick your training days to see '
              'your week here.',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            )
          else
            _WeekDayDetails(
              day: selected,
              // Only label sessions with their plan when there's a choice.
              showPlanTitles: week.plans.length > 1,
            ),
        ],
      ),
    );
  }
}

class _WeekDayChip extends StatelessWidget {
  const _WeekDayChip({
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final ScheduledDay day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final training = day.isTrainingDay;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Text(
            day.weekday.substring(0, 1),
            style: TextStyle(
              color: day.isToday ? palette.accent : palette.textMuted,
              fontSize: 11,
              fontWeight: day.isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? palette.accent
                  : training
                  ? palette.accentSoft
                  : Colors.transparent,
              border: Border.all(
                color: day.isToday && !selected
                    ? palette.accent
                    : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Text(
              '${day.date.day}',
              style: TextStyle(
                color: selected
                    ? palette.background
                    : training
                    ? palette.textPrimary
                    : palette.textMuted,
                fontSize: 13,
                fontWeight: training ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 5),
          // Done → green check; scheduled → dot; rest → nothing.
          SizedBox(
            height: 12,
            child: day.completed
                ? const Icon(Icons.check, size: 12, color: Color(0xFF4CAF50))
                : training
                ? Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _WeekDayDetails extends StatelessWidget {
  const _WeekDayDetails({required this.day, required this.showPlanTitles});

  final ScheduledDay day;
  final bool showPlanTitles;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    final title = day.isToday ? 'Today' : day.weekday;

    if (!day.isTrainingDay) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title · Rest day',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            day.completed
                ? 'Nothing scheduled, but you trained anyway. Nice.'
                : 'Nothing scheduled — recover and come back stronger.',
            style: TextStyle(color: palette.textSecondary, fontSize: 13),
          ),
        ],
      );
    }

    // Keep the card compact when several plans share a day.
    final maxShown = day.sessions.length > 1 ? 3 : 6;
    final single = day.sessions.length == 1 ? day.sessions.single : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                single != null ? '$title · ${single.name}' : title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (day.completed)
              const Text(
                'Done',
                style: TextStyle(
                  color: Color(0xFF4CAF50),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        for (final session in day.sessions) ...[
          const SizedBox(height: 8),
          if (single == null || showPlanTitles)
            Text.rich(
              TextSpan(
                children: [
                  if (single == null)
                    TextSpan(
                      text: session.name,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (single == null && showPlanTitles)
                    const TextSpan(text: ' · '),
                  if (showPlanTitles) TextSpan(text: session.planTitle),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.accent, fontSize: 12),
            ),
          ..._exerciseLines(palette, session, maxShown),
        ],
      ],
    );
  }

  List<Widget> _exerciseLines(
    CorelyColors palette,
    ScheduledSession session,
    int maxShown,
  ) {
    final shown = session.exercises.take(maxShown).toList();
    final more = session.exercises.length - shown.length;
    return [
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            'No exercises added to this day yet.',
            style: TextStyle(color: palette.textSecondary, fontSize: 13),
          ),
        ),
      for (final e in shown)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textSecondary, fontSize: 13),
                ),
              ),
              if (e.prescription != null)
                Text(
                  e.prescription!,
                  style: TextStyle(color: palette.textMuted, fontSize: 12),
                ),
            ],
          ),
        ),
      if (more > 0)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '+$more more',
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
        ),
    ];
  }
}
