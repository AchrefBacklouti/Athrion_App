import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/Views/main_app/stats/achievements_page.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/avatar_service.dart';

/// Opens the athlete page (level, XP, challenges, achievements). Every entry
/// point — the home Achievements card and the stats Hunter Status card —
/// goes through here so they always land on the same page.
Future<void> openAthleteProfile(BuildContext context) {
  final level = AchievementService.currentLevel();
  final name = UserProvider.instance.userProfile?.fullName ?? '';
  return Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (_, a, __) => AthleteProfilePage(
        athleteName: name.isNotEmpty ? name : 'Ash',
        athleteSubtitle: level.title,
        level: level.level,
        currentXp: level.xpIntoLevel,
        maxXp: level.xpForLevel,
      ),
      transitionsBuilder: (_, a, __, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
      transitionDuration: const Duration(milliseconds: 380),
    ),
  );
}

// ─────────────────────────────────────────────
// Data model for a claimable workout
// ─────────────────────────────────────────────
class WorkoutChallenge {
  /// Stable key stored with each claim — never rename a shipped id.
  final String id;
  final String title;
  final int xp;

  /// Repeatable challenges can be claimed once per day, others once ever.
  final bool repeatable;
  final IconData icon;
  final Color iconColor;
  bool claimed;

  WorkoutChallenge({
    required this.id,
    required this.title,
    required this.xp,
    required this.repeatable,
    required this.icon,
    required this.iconColor,
    this.claimed = false,
  });
}

// ─────────────────────────────────────────────
// Floating XP orb widget (overlay)
// ─────────────────────────────────────────────
class _XpOrb extends StatefulWidget {
  final Offset start;
  final Offset end;
  final Color color;
  final Duration delay;
  final VoidCallback onLand;

  const _XpOrb({
    required this.start,
    required this.end,
    required this.color,
    required this.delay,
    required this.onLand,
  });

  @override
  State<_XpOrb> createState() => _XpOrbState();
}

class _XpOrbState extends State<_XpOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _progress;

  // Bezier control point — arc upward then curve to the bar
  late final Offset _ctrl1;

  @override
  void initState() {
    super.initState();
    final rng = math.Random();
    _ctrl1 = Offset(
      widget.start.dx +
          (widget.end.dx - widget.start.dx) * 0.35 +
          (rng.nextDouble() - 0.5) * 60,
      widget.start.dy - 60 - rng.nextDouble() * 40,
    );

    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 480 + rng.nextInt(120)),
    );

    _progress = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);

    Future.delayed(widget.delay, () {
      if (mounted) {
        _ctrl.forward().whenComplete(() {
          widget.onLand();
        });
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Offset _bezier(double t) {
    final s = widget.start;
    final e = widget.end;
    final c = _ctrl1;
    return Offset(
      (1 - t) * (1 - t) * s.dx + 2 * (1 - t) * t * c.dx + t * t * e.dx,
      (1 - t) * (1 - t) * s.dy + 2 * (1 - t) * t * c.dy + t * t * e.dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      builder: (_, __) {
        final t = _progress.value;
        final pos = _bezier(t);
        // Shrink to nothing as the orb lands
        final scale = t > 0.82
            ? (1.0 - (t - 0.82) / 0.18).clamp(0.0, 1.0)
            : 1.0;
        return Positioned(
          left: pos.dx - 6,
          top: pos.dy - 6,
          child: Transform.scale(
            scale: scale,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.7),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Athlete Profile / Challenges Page
// ─────────────────────────────────────────────
class AthleteProfilePage extends StatefulWidget {
  final String athleteName;
  final String athleteSubtitle;
  final int level;
  final int currentXp;
  final int maxXp;

  const AthleteProfilePage({
    super.key,
    this.athleteName = 'Ash',
    this.athleteSubtitle = 'Rookie Athlete',
    this.level = 1,
    this.currentXp = 301,
    this.maxXp = 1500,
  });

  @override
  State<AthleteProfilePage> createState() => _AthleteProfilePageState();
}

class _AthleteProfilePageState extends State<AthleteProfilePage>
    with TickerProviderStateMixin {
  late double _currentXp;

  // Tracks the animated/displayed XP value
  late AnimationController _xpAnimCtrl;
  late Animation<double> _xpAnim;
  double _displayedXp = 0;

  // Key for the XP bar to get its global position
  final GlobalKey _xpBarKey = GlobalKey();

  // Active orb widgets
  final List<Widget> _orbs = [];

  late final List<WorkoutChallenge> _workouts = [
    WorkoutChallenge(
      id: 'strength_session',
      title: 'Foundational Strength Training (Day 1)',
      xp: 122,
      repeatable: true,
      icon: Icons.fitness_center,
      iconColor: AppTheme.accent,
    ),
    WorkoutChallenge(
      id: 'cardio_hiit',
      title: 'Focus Cardio Session (High Intensity)',
      xp: 122,
      repeatable: true,
      icon: Icons.directions_run,
      iconColor: const Color(0xFFf0a050),
    ),
    WorkoutChallenge(
      id: 'run_5k',
      title: 'Endurance Challenge: 5K timed run',
      xp: 250,
      repeatable: false,
      icon: Icons.timer,
      iconColor: const Color(0xFF68c87a),
    ),
    WorkoutChallenge(
      id: 'meal_logged',
      title: 'Nutritional Compliance (Meal Logged)',
      xp: 80,
      repeatable: true,
      icon: Icons.restaurant,
      iconColor: AppTheme.accent_2,
    ),
    WorkoutChallenge(
      id: 'week_full_body',
      title: 'End-of-Week Full Body Challenge',
      xp: 40,
      repeatable: true,
      icon: Icons.star_outline,
      iconColor: const Color(0xFFf5c060),
    ),
  ];

  // Real level/XP (workouts + claims + achievements). The widget's
  // level/XP parameters are only used if the service isn't available.
  late LevelInfo? _level;
  int get _maxXp => _level?.xpForLevel ?? widget.maxXp;
  int get _levelNumber => _level?.level ?? widget.level;
  String get _subtitle => _level?.title ?? widget.athleteSubtitle;

  @override
  void initState() {
    super.initState();
    _level = _readLevel();
    for (final w in _workouts) {
      w.claimed = _isClaimed(w);
    }
    _currentXp = (_level?.xpIntoLevel ?? widget.currentXp).toDouble();
    _displayedXp = _currentXp;

    _xpAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _xpAnim =
        Tween<double>(begin: _currentXp, end: _currentXp).animate(
          CurvedAnimation(parent: _xpAnimCtrl, curve: Curves.easeOut),
        )..addListener(() {
          setState(() => _displayedXp = _xpAnim.value);
        });
    // Claims can unlock achievements, which add more XP shortly after.
    AchievementService.changes.addListener(_syncLevel);
  }

  @override
  void dispose() {
    AchievementService.changes.removeListener(_syncLevel);
    _xpAnimCtrl.dispose();
    super.dispose();
  }

  static LevelInfo? _readLevel() {
    try {
      return AchievementService.currentLevel();
    } catch (_) {
      return null; // storage not opened (e.g. widget previews)
    }
  }

  static bool _isClaimed(WorkoutChallenge w) {
    try {
      return ChallengeClaimService.isClaimed(w.id, repeatable: w.repeatable);
    } catch (_) {
      return false;
    }
  }

  /// Moves the bar to the stored XP. Waits while orbs are still flying so
  /// the animation isn't cut short; the last orb calls this again.
  void _syncLevel() {
    if (!mounted || _orbs.isNotEmpty) return;
    final level = _readLevel();
    if (level == null) return;
    final levelledUp = level.level != _levelNumber;
    setState(() => _level = level);
    _animateXpTo(
      level.xpIntoLevel.toDouble(),
      from: levelledUp ? 0 : _displayedXp,
    );
  }

  void _animateXpTo(double target, {required double from}) {
    _currentXp = target;
    _xpAnim =
        Tween<double>(begin: from, end: target).animate(
          CurvedAnimation(parent: _xpAnimCtrl, curve: Curves.easeOut),
        )..addListener(() {
          setState(() => _displayedXp = _xpAnim.value);
        });
    _xpAnimCtrl
      ..reset()
      ..forward();
  }

  // ── Called per orb landing ──────────────────
  void _onOrbLand(double xpChunk) {
    // Fills up to the end of the bar; a level-up is applied by _syncLevel
    // once the last orb lands.
    final newXp = (_currentXp + xpChunk).clamp(0.0, _maxXp.toDouble());
    _currentXp = newXp;

    // Re-drive the tween from the current displayed value to the new target
    _xpAnim =
        Tween<double>(begin: _displayedXp, end: _currentXp).animate(
          CurvedAnimation(parent: _xpAnimCtrl, curve: Curves.easeOut),
        )..addListener(() {
          setState(() => _displayedXp = _xpAnim.value);
        });
    _xpAnimCtrl
      ..reset()
      ..forward();
  }

  // ── Get the global center-right of the XP bar ─
  Offset _getBarTarget() {
    final ro = _xpBarKey.currentContext?.findRenderObject() as RenderBox?;
    if (ro == null) return Offset.zero;
    final pos = ro.localToGlobal(Offset.zero);
    final size = ro.size;
    // Target the fill edge (current progress point)
    final fraction = (_displayedXp / _maxXp).clamp(0.0, 1.0);
    return Offset(pos.dx + size.width * fraction, pos.dy + size.height / 2);
  }

  // ── Spawn orbs from button position ──────────
  void _claimXp(WorkoutChallenge w, Offset btnGlobalCenter) {
    if (w.claimed) return;
    setState(() => w.claimed = true);

    // Save first; the orbs are just the animation.
    ChallengeClaimService.claim(w.id, xp: w.xp, repeatable: w.repeatable).then((
      saved,
    ) {
      if (!saved && mounted) setState(() => w.claimed = _isClaimed(w));
    });

    const orbCount = 8;
    final xpPerOrb = w.xp / orbCount;
    final barTarget = _getBarTarget();

    const orbColors = [
      AppTheme.accent,
      AppTheme.accent_2,
      Color(0xFF5C9BFF),
      Color(0xFF7FDBFF),
      Color(0xFF448AFF),
    ];

    for (int i = 0; i < orbCount; i++) {
      final delay = Duration(milliseconds: i * 55);
      final color = orbColors[i % orbColors.length];

      late Widget orb;
      orb = _XpOrb(
        start: btnGlobalCenter,
        end: barTarget,
        color: color,
        delay: delay,
        onLand: () {
          _onOrbLand(xpPerOrb);
          setState(() => _orbs.remove(orb));
          // Last orb: settle on the stored XP (handles level-ups and any
          // achievement the claim unlocked).
          if (_orbs.isEmpty) _syncLevel();
        },
      );

      setState(() => _orbs.add(orb));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: const Text('Athlete Profile')),
      body: Stack(
        children: [
          SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAthleteRow(context),
                const SizedBox(height: 20),
                _buildSectionLabel(context, 'Available Workouts'),
                const SizedBox(height: 10),
                Expanded(child: _buildWorkoutList()),
                _buildAchievementsButton(context),
              ],
            ),
          ),
          // Orb overlay — rendered on top of everything
          ..._orbs,
        ],
      ),
    );
  }

  // ── Athlete identity row ──────────────────────
  Widget _buildAthleteRow(BuildContext context) {
    final c = context.colors;
    final xpFraction = (_displayedXp / _maxXp).clamp(0.0, 1.0);
    final initial = widget.athleteName.isNotEmpty
        ? widget.athleteName[0].toUpperCase()
        : 'A';
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Avatar — the user's photo if set, otherwise their initial
          ValueListenableBuilder<Uint8List?>(
            valueListenable: AvatarService.avatar,
            builder: (context, bytes, _) => Container(
              width: 52,
              height: 52,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppTheme.accent,
                    AppTheme.accent.withValues(alpha: 0.6),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.center,
              child: bytes != null
                  ? Image.memory(
                      bytes,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          // Name + level
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.athleteName,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$_subtitle  ·  Level $_levelNumber',
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 8),
                // XP bar — keyed so we can find its position
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    key: _xpBarKey,
                    child: LinearProgressIndicator(
                      value: xpFraction,
                      minHeight: 6,
                      backgroundColor: c.border,
                      valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_displayedXp.round()} / $_maxXp XP',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Scrollable workout list ───────────────────
  Widget _buildWorkoutList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: _workouts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _WorkoutRow(
        challenge: _workouts[i],
        onClaim: (Offset btnCenter) => _claimXp(_workouts[i], btnCenter),
      ),
    );
  }

  Widget _buildAchievementsButton(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AchievementsPage()),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Image.asset('assets/img/achieve.png', width: 30, height: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Achievements',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'See Achievements',
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.textMuted, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        color: context.colors.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 1.8,
      ),
    ),
  );
}

// ─────────────────────────────────────────────
// Workout row card
// ─────────────────────────────────────────────
class _WorkoutRow extends StatelessWidget {
  final WorkoutChallenge challenge;
  // Returns the global center of the claim button
  final void Function(Offset btnCenter) onClaim;

  const _WorkoutRow({required this.challenge, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          // Icon box
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: challenge.iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(challenge.icon, color: challenge.iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          // Title + XP label
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  challenge.title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '+${challenge.xp} XP'
                  '${challenge.repeatable ? ' · Daily' : ''}',
                  style: TextStyle(
                    color: challenge.claimed ? c.textMuted : c.textSecondary,
                    fontSize: 11,
                    decoration: challenge.claimed
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Claim button — uses a Builder to get its own RenderBox
          Builder(
            builder: (btnCtx) => GestureDetector(
              onTap: challenge.claimed
                  ? null
                  : () {
                      final ro = btnCtx.findRenderObject() as RenderBox?;
                      if (ro == null) return;
                      final center = ro.localToGlobal(
                        ro.size.center(Offset.zero),
                      );
                      onClaim(center);
                    },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: challenge.claimed ? c.surfaceRaised : c.accent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: challenge.claimed ? c.border : c.accent,
                  ),
                ),
                child: Text(
                  challenge.claimed ? 'CLAIMED' : 'CLAIM XP',
                  style: TextStyle(
                    color: challenge.claimed ? c.textMuted : Colors.black,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
