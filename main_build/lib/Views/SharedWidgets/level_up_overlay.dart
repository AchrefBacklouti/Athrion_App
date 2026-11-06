import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/achievement_service.dart';

/// Full-screen level-up celebration: light rays, a shockwave ring, a
/// particle burst and the new level popping in. Tap anywhere to close.
class LevelUpOverlay {
  LevelUpOverlay._();

  static Future<void> show(BuildContext context, LevelUp levelUp) {
    HapticFeedback.heavyImpact();
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Level up',
      barrierColor: Colors.black.withValues(alpha: 0.78),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => _LevelUpView(levelUp: levelUp),
      transitionBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }
}

class _LevelUpView extends StatefulWidget {
  final LevelUp levelUp;
  const _LevelUpView({required this.levelUp});

  @override
  State<_LevelUpView> createState() => _LevelUpViewState();
}

class _LevelUpViewState extends State<_LevelUpView>
    with TickerProviderStateMixin {
  // One-shot entrance (burst, badge pop, text) and an endless loop
  // (ray rotation, glow pulse, text shimmer).
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat();

  late final List<_Particle> _particles = _Particle.burst(70);

  @override
  void initState() {
    super.initState();
    // Second thump as the badge lands.
    Future.delayed(const Duration(milliseconds: 420), () {
      if (mounted) HapticFeedback.mediumImpact();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _interval(
    double begin,
    double end, [
    Curve curve = Curves.easeOut,
  ]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final up = widget.levelUp;
    final rays = _interval(0.0, 0.5);
    final shockwave = _interval(0.05, 0.55, Curves.easeOutCubic);
    final burst = _interval(0.08, 1.0, Curves.linear);
    final badge = _interval(0.1, 0.55, Curves.elasticOut);
    final count = _interval(0.2, 0.6);
    final title = _interval(0.4, 0.7, Curves.easeOutBack);
    final details = _interval(0.55, 0.85);
    final button = _interval(0.75, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(),
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _loop]),
          builder: (context, _) {
            final pulse = 0.5 + 0.5 * math.sin(_loop.value * math.pi * 8);
            final shownLevel = (up.from + (up.to.level - up.from) * count.value)
                .round();

            return Stack(
              alignment: Alignment.center,
              children: [
                // Rotating light rays
                Positioned.fill(
                  child: CustomPaint(
                    painter: _RaysPainter(
                      rotation: _loop.value * 2 * math.pi,
                      opacity: rays.value * (0.75 + 0.25 * pulse),
                    ),
                  ),
                ),
                // Shockwave ring
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ShockwavePainter(progress: shockwave.value),
                  ),
                ),
                // Particle burst
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BurstPainter(
                      particles: _particles,
                      t: burst.value,
                    ),
                  ),
                ),
                // Badge + text
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: title.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 24 * (1 - title.value)),
                        child: _ShimmerText(
                          'LEVEL UP!',
                          shimmer: _loop.value * 4 % 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Transform.scale(
                      scale: badge.value,
                      child: _Badge(level: shownLevel, glow: pulse),
                    ),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: details.value,
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - details.value)),
                        child: _Details(levelUp: up),
                      ),
                    ),
                    const SizedBox(height: 36),
                    Opacity(
                      opacity: button.value,
                      child: FilledButton(
                        onPressed: button.value < 0.5
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.accent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 40,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Keep going',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── Pieces ──────────────────────────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final int level;
  final double glow;
  const _Badge({required this.level, required this.glow});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      height: 150,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.accent_2, AppTheme.accent],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accent.withValues(alpha: 0.55 + 0.3 * glow),
            blurRadius: 40 + 25 * glow,
            spreadRadius: 4 + 6 * glow,
          ),
          BoxShadow(
            color: AppTheme.accent_2.withValues(alpha: 0.35),
            blurRadius: 90,
            spreadRadius: 10,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'LEVEL',
            style: TextStyle(
              color: Colors.black,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
            ),
          ),
          Text(
            '$level',
            style: const TextStyle(
              color: Colors.black,
              fontSize: 64,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final LevelUp levelUp;
  const _Details({required this.levelUp});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          levelUp.to.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (levelUp.newRank) const _Chip('New rank unlocked', gold: true),
            if (levelUp.levelsGained > 1)
              _Chip('+${levelUp.levelsGained} levels'),
            _Chip('${levelUp.to.xpForLevel} XP to next level'),
          ],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final bool gold;
  const _Chip(this.text, {this.gold = false});

  @override
  Widget build(BuildContext context) {
    final color = gold ? const Color(0xFFF5C060) : AppTheme.accent_2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Big title with a light band sweeping across it.
class _ShimmerText extends StatelessWidget {
  final String text;
  final double shimmer; // 0..1 position of the sweep
  const _ShimmerText(this.text, {required this.shimmer});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) {
        final x = -1.0 + 3.0 * shimmer;
        return LinearGradient(
          begin: Alignment(x - 1, 0),
          end: Alignment(x + 1, 0),
          colors: const [
            AppTheme.accent,
            AppTheme.accent_2,
            Colors.white,
            AppTheme.accent_2,
            AppTheme.accent,
          ],
          stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
        ).createShader(bounds);
      },
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 44,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ─── Painters ────────────────────────────────────────────────────────────────

/// Soft wedges of light spinning slowly behind the badge.
class _RaysPainter extends CustomPainter {
  final double rotation;
  final double opacity;
  const _RaysPainter({required this.rotation, required this.opacity});

  static const int _count = 14;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.longestSide * 0.75;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.accent_2.withValues(alpha: 0.35 * opacity),
          AppTheme.accent.withValues(alpha: 0.12 * opacity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    const sweep = math.pi / _count * 0.55;
    for (var i = 0; i < _count; i++) {
      final a = rotation + i * 2 * math.pi / _count;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + radius * math.cos(a - sweep),
          center.dy + radius * math.sin(a - sweep),
        )
        ..lineTo(
          center.dx + radius * math.cos(a + sweep),
          center.dy + radius * math.sin(a + sweep),
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) =>
      old.rotation != rotation || old.opacity != opacity;
}

/// A ring that blasts outward and fades.
class _ShockwavePainter extends CustomPainter {
  final double progress;
  const _ShockwavePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = size.center(Offset.zero);
    final fade = 1 - progress;
    for (final (scale, width) in [(1.0, 6.0), (0.7, 3.0)]) {
      canvas.drawCircle(
        center,
        40 + size.shortestSide * 0.7 * progress * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * fade + 0.5
          ..color = AppTheme.accent_2.withValues(alpha: 0.8 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_ShockwavePainter old) => old.progress != progress;
}

class _Particle {
  final double angle;
  final double speed; // fraction of the screen's short side
  final double size;
  final Color color;
  final bool spark; // streak instead of dot

  const _Particle(this.angle, this.speed, this.size, this.color, this.spark);

  static const _colors = [
    AppTheme.accent,
    AppTheme.accent_2,
    Colors.white,
    Color(0xFFF5C060),
  ];

  static List<_Particle> burst(int count) {
    final rng = math.Random();
    return List.generate(count, (i) {
      return _Particle(
        rng.nextDouble() * 2 * math.pi,
        0.25 + rng.nextDouble() * 0.45,
        2 + rng.nextDouble() * 4,
        _colors[rng.nextInt(_colors.length)],
        rng.nextDouble() < 0.4,
      );
    });
  }
}

/// Particles fly out from the badge, slow down, fall slightly and fade.
class _BurstPainter extends CustomPainter {
  final List<_Particle> particles;
  final double t;
  const _BurstPainter({required this.particles, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero) + const Offset(0, 10);
    final reach = size.shortestSide;
    final travel = Curves.easeOutCubic.transform(t);
    final gravity = 120 * t * t;
    final alpha = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;

    for (final p in particles) {
      final dir = Offset(math.cos(p.angle), math.sin(p.angle));
      final pos =
          center + dir * (reach * p.speed * travel) + Offset(0, gravity);
      final paint = Paint()..color = p.color.withValues(alpha: alpha);
      if (p.spark) {
        paint
          ..strokeWidth = p.size * 0.6
          ..strokeCap = StrokeCap.round;
        // Streak trails behind the particle, shortening as it slows.
        canvas.drawLine(pos - dir * (24 * (1 - travel) + 4), pos, paint);
      } else {
        canvas.drawCircle(pos, p.size * (1 - 0.4 * t), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
