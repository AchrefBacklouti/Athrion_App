import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/toggle_unit.dart';
import 'package:main_build/data/muscle_balance.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:xml/xml.dart';

import 'recovery_check_in_page.dart';

// ─────────────────────────────────────────────
// Muscle colours
// ─────────────────────────────────────────────
const Color kMuscleUntrained = Color(0xFF8A8F98);
const Color kMuscleFatigued = Color(0xFFE53935);
const Color kMuscleRecovering = Color(0xFFFFD600);
const Color kMuscleRecovered = Color(0xFF68F868);

Color recoveryStatusColor(RecoveryStatus status) => switch (status) {
  RecoveryStatus.untrained => kMuscleUntrained,
  RecoveryStatus.fatigued => kMuscleFatigued,
  RecoveryStatus.recovering => kMuscleRecovering,
  RecoveryStatus.recovered => kMuscleRecovered,
};

/// Colour per muscle for the given view.
Map<MuscleGroup, Color> _muscleColors({required bool isRecovery}) {
  if (!isRecovery) {
    final balance = currentMuscleBalance();
    return {
      for (final m in MuscleGroup.values) m: balanceColor(balance.deviation[m]),
    };
  }
  final states = MuscleRecoveryService.allStates();
  return {
    for (final m in MuscleGroup.values)
      m: recoveryStatusColor(states[m]?.status ?? RecoveryStatus.untrained),
  };
}

String _colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

// ─────────────────────────────────────────────
// SVG colour injection
// ─────────────────────────────────────────────
Future<String> _buildColoredSvg(
  String assetPath,
  Map<MuscleGroup, Color> muscleColors, {
  required Color bgColor,
  required Color outlineColor,
}) async {
  String svg = await rootBundle.loadString(assetPath);

  final bgHex = _colorToHex(bgColor);
  final outlineHex = _colorToHex(outlineColor);

  // Step 1 — blank every white/black stroke & fill → background colour
  // Handles both SVG attribute form (stroke="white") and CSS style form (stroke:white)
  svg = svg
      .replaceAll('stroke="white"', 'stroke="$bgHex"')
      .replaceAll('stroke="#FFFFFF"', 'stroke="$bgHex"')
      .replaceAll('stroke="#ffffff"', 'stroke="$bgHex"')
      .replaceAll('stroke="#000000"', 'stroke="$bgHex"')
      .replaceAll('stroke="black"', 'stroke="$bgHex"')
      .replaceAll('stroke="#000"', 'stroke="$bgHex"')
      .replaceAll('fill="white"', 'fill="$bgHex"')
      .replaceAll('fill="#FFFFFF"', 'fill="$bgHex"')
      .replaceAll('fill="#ffffff"', 'fill="$bgHex"')
      .replaceAll('fill="#D9D9D9"', 'fill="$bgHex"')
      // CSS style="" variants
      .replaceAll('stroke:white', 'stroke:$bgHex')
      .replaceAll('stroke:#FFFFFF', 'stroke:$bgHex')
      .replaceAll('stroke:#ffffff', 'stroke:$bgHex')
      .replaceAll('stroke:#000000', 'stroke:$bgHex')
      .replaceAll('stroke:black', 'stroke:$bgHex')
      .replaceAll('stroke:#000', 'stroke:$bgHex')
      .replaceAll('fill:white', 'fill:$bgHex')
      .replaceAll('fill:#FFFFFF', 'fill:$bgHex')
      .replaceAll('fill:#ffffff', 'fill:$bgHex')
      .replaceAll('fill:#D9D9D9', 'fill:$bgHex');

  // Step 2 — restore humanoid silhouette strokes → outlineColour (textPrimary)
  // face.svg uses id="front_outline"; back.svg uses id="back_ouline" (SVG typo)
  // Handles <path>, self-closing <g>, and <g>…</g> with stroke as attribute OR in style=""
  String applyOutline(String s) => s
      .replaceAll(
        RegExp(r'\bstroke="[^"]*"', caseSensitive: false),
        'stroke="$outlineHex"',
      )
      .replaceAllMapped(
        RegExp(r'\bstroke:([^;}" ]+)', caseSensitive: false),
        (_) => 'stroke:$outlineHex',
      );

  for (final outlineId in ['front_outline', 'back_ouline']) {
    final eid = RegExp.escape(outlineId);

    // Self-closing <path id="outlineId" … />
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<path\b)([^>]*\bid="' + eid + r'"[^>]*?)(/>)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${applyOutline(m[2]!)}${m[3]}',
    );

    // Non-self-closing <path id="outlineId" …> … </path>
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<path\b)([^>]*\bid="' + eid + r'"[^>]*?)>(.*?)(</path>)',
        caseSensitive: false,
        dotAll: true,
      ),
      (m) => '${m[1]}${applyOutline(m[2]!)}>${m[3]}${m[4]}',
    );

    // <g id="outlineId" …> … </g> — fix opening tag attrs + all child strokes
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<g\b)([^>]*\bid="' + eid + r'"[^>]*)(>)(.*?)(</g>)',
        caseSensitive: false,
        dotAll: true,
      ),
      (m) =>
          '${m[1]}${applyOutline(m[2]!)}${m[3]}${applyOutline(m[4]!)}${m[5]}',
    );
  }

  // Step 3 — per-muscle fill. Parsed as XML because muscle groups nest
  // (e.g. abs > abs_up), which a regex can't match reliably. Strokes stay
  // background-coloured so adjacent muscles keep a visible gap.
  final doc = XmlDocument.parse(svg);
  final byId = <String, XmlElement>{
    for (final el in doc.descendantElements)
      if (el.getAttribute('id') case final id?) id: el,
  };
  for (final entry in muscleColors.entries) {
    final hex = _colorToHex(entry.value);
    for (final id in entry.key.svgIds) {
      final root = byId[id];
      if (root == null) continue;
      for (final el in [root, ...root.descendantElements]) {
        final fill = el.getAttribute('fill');
        if (fill != null && fill != 'none') el.setAttribute('fill', hex);
      }
    }
  }

  return doc.toXmlString();
}

// ─────────────────────────────────────────────
// SVG cache
//
// Keyed by asset, view, theme colours and the muscle colours, so an SVG is
// only rebuilt when something visible actually changed (a workout, time
// moving a muscle into the next band, or a theme change).
// ─────────────────────────────────────────────
class _SvgCache {
  static final Map<String, String> _svgs = {};
  static final Map<String, Future<String>> _pending = {};

  static String key({
    required String asset,
    required bool isRecovery,
    required Color bgColor,
    required Color outlineColor,
    required Map<MuscleGroup, Color> muscleColors,
  }) {
    final signature = [
      for (final m in MuscleGroup.values)
        (muscleColors[m]?.toARGB32() ?? 0).toRadixString(16),
    ].join(',');
    return '$asset|$isRecovery|${bgColor.toARGB32()}|'
        '${outlineColor.toARGB32()}|$signature';
  }

  static String? get(String key) => _svgs[key];

  static Future<String> build(
    String key, {
    required String asset,
    required Color bgColor,
    required Color outlineColor,
    required Map<MuscleGroup, Color> muscleColors,
  }) {
    final cached = _svgs[key];
    if (cached != null) return Future.value(cached);
    return _pending.putIfAbsent(key, () async {
      try {
        final svg = await _buildColoredSvg(
          asset,
          muscleColors,
          bgColor: bgColor,
          outlineColor: outlineColor,
        );
        // Drop stale versions of the same asset/view/theme.
        final prefix = key.substring(0, key.lastIndexOf('|'));
        _svgs.removeWhere((k, _) => k.startsWith('$prefix|'));
        _svgs[key] = svg;
        return svg;
      } finally {
        _pending.remove(key);
      }
    });
  }
}

// ─────────────────────────────────────────────
// View mode
// ─────────────────────────────────────────────
enum AnatomyViewMode { both, frontOnly, backOnly }

// ─────────────────────────────────────────────
// AnatomyView widget
// ─────────────────────────────────────────────
class AnatomyView extends StatefulWidget {
  final bool isRecovery;
  final AnatomyViewMode viewMode;
  final ValueChanged<AnatomyViewMode> onViewModeChanged;

  /// Width of the figure in front-only / back-only mode.
  final double figureWidth;

  const AnatomyView({
    super.key,
    required this.isRecovery,
    required this.viewMode,
    required this.onViewModeChanged,
    this.figureWidth = 220,
  });

  @override
  State<AnatomyView> createState() => _AnatomyViewState();
}

class _AnatomyViewState extends State<AnatomyView> {
  // Last SVGs shown, kept on screen while a recoloured version builds.
  String? _shownFront;
  String? _shownBack;

  // Recovery rises with time, so re-check the colours every minute. The
  // SVG is only rebuilt if a muscle actually changed band.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    MuscleRecoveryService.changes.addListener(_onRecoveryChanged);
    _clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _onRecoveryChanged(),
    );
  }

  @override
  void dispose() {
    _clock?.cancel();
    MuscleRecoveryService.changes.removeListener(_onRecoveryChanged);
    super.dispose();
  }

  void _onRecoveryChanged() {
    if (mounted) setState(() {});
  }

  ({String front, String back}) _assets(bool isDark) => isDark
      ? (
          front: 'assets/img/anatomy/face.svg',
          back: 'assets/img/anatomy/back.svg',
        )
      : (
          front: 'assets/img/anatomy/face_light.svg',
          back: 'assets/img/anatomy/back_light.svg',
        );

  /// Returns the cached SVG for [asset], or starts building it (and
  /// rebuilds this widget when it's ready).
  String? _svgFor(
    String asset,
    bool isRecovery,
    Map<MuscleGroup, Color> muscleColors,
  ) {
    final bgColor = context.colors.background; // invisible strokes
    final outlineColor = context.colors.textPrimary; // silhouette stroke
    final key = _SvgCache.key(
      asset: asset,
      isRecovery: isRecovery,
      bgColor: bgColor,
      outlineColor: outlineColor,
      muscleColors: muscleColors,
    );
    final cached = _SvgCache.get(key);
    if (cached != null) return cached;
    _SvgCache.build(
      key,
      asset: asset,
      bgColor: bgColor,
      outlineColor: outlineColor,
      muscleColors: muscleColors,
    ).then((_) {
      if (mounted) setState(() {});
    });
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assets = _assets(isDark);
    final colors = _muscleColors(isRecovery: widget.isRecovery);
    final front = _svgFor(assets.front, widget.isRecovery, colors);
    final back = _svgFor(assets.back, widget.isRecovery, colors);
    // Warm the other view so the Recovery/Balance toggle is instant.
    final otherColors = _muscleColors(isRecovery: !widget.isRecovery);
    _svgFor(assets.front, !widget.isRecovery, otherColors);
    _svgFor(assets.back, !widget.isRecovery, otherColors);

    if (front != null && back != null) {
      _shownFront = front;
      _shownBack = back;
    }

    final frontSvg = _shownFront;
    final backSvg = _shownBack;
    if (frontSvg == null || backSvg == null) {
      return SizedBox(
        height: 260,
        child: Center(
          child: CircularProgressIndicator(color: context.colors.accent),
        ),
      );
    }

    return Column(
      children: [
        _ViewModeSelector(
          current: widget.viewMode,
          onChanged: widget.onViewModeChanged,
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          child: _buildFigures(frontSvg, backSvg),
        ),
      ],
    );
  }

  Widget _buildFigures(String frontSvg, String backSvg) {
    switch (widget.viewMode) {
      case AnatomyViewMode.both:
        return Row(
          key: const ValueKey('both'),
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 195 / 285,
                child: SvgPicture.string(frontSvg),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AspectRatio(
                aspectRatio: 191 / 281,
                child: SvgPicture.string(backSvg),
              ),
            ),
          ],
        );
      case AnatomyViewMode.frontOnly:
        return Center(
          key: const ValueKey('front'),
          child: SizedBox(
            width: widget.figureWidth,
            child: AspectRatio(
              aspectRatio: 195 / 285,
              child: SvgPicture.string(frontSvg),
            ),
          ),
        );
      case AnatomyViewMode.backOnly:
        return Center(
          key: const ValueKey('back'),
          child: SizedBox(
            width: widget.figureWidth,
            child: AspectRatio(
              aspectRatio: 191 / 281,
              child: SvgPicture.string(backSvg),
            ),
          ),
        );
    }
  }
}

// ─────────────────────────────────────────────
// Recovery details: check-in entry point + per-muscle list
// ─────────────────────────────────────────────
class _RecoveryDetails extends StatefulWidget {
  const _RecoveryDetails();

  @override
  State<_RecoveryDetails> createState() => _RecoveryDetailsState();
}

class _RecoveryDetailsState extends State<_RecoveryDetails> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    MuscleRecoveryService.changes.addListener(_refresh);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _clock?.cancel();
    MuscleRecoveryService.changes.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final states =
        MuscleRecoveryService.allStates().values
            .where((s) => s.baseRecovery < 100)
            .toList()
          ..sort((a, b) => a.recovery.compareTo(b.recovery));
    final checkedIn = MuscleRecoveryService.checkedInToday;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recovery details',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (states.isNotEmpty)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RecoveryCheckInPage(),
                    ),
                  ),
                  icon: Icon(
                    checkedIn ? Icons.check_circle : Icons.edit_note,
                    size: 18,
                  ),
                  label: Text(checkedIn ? 'Checked in' : 'Daily check-in'),
                  style: TextButton.styleFrom(foregroundColor: c.accent),
                ),
            ],
          ),
          if (states.isEmpty)
            Text(
              'Finish a workout to see how your muscles recover.',
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
          if (states.isNotEmpty && !checkedIn)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Check in with your sleep, drinks and soreness for a more '
                'accurate estimate.',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
            ),
          for (final s in states)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: recoveryStatusColor(s.status),
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s.muscle.label,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${s.recovery.round()}%',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (s.aiReason != null && s.aiAdjustment != 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 18, top: 2),
                      child: Text(
                        s.aiReason!,
                        style: TextStyle(color: c.textMuted, fontSize: 12),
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

// ─────────────────────────────────────────────
// View-mode selector
// ─────────────────────────────────────────────
class _ViewModeSelector extends StatelessWidget {
  final AnatomyViewMode current;
  final ValueChanged<AnatomyViewMode> onChanged;
  const _ViewModeSelector({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        _ModeBtn(
          icon: Icons.view_column_rounded,
          label: 'Both',
          active: current == AnatomyViewMode.both,
          onTap: () => onChanged(AnatomyViewMode.both),
        ),
        const SizedBox(width: 6),
        _ModeBtn(
          icon: Icons.person_rounded,
          label: 'Front',
          active: current == AnatomyViewMode.frontOnly,
          onTap: () => onChanged(AnatomyViewMode.frontOnly),
        ),
        const SizedBox(width: 6),
        _ModeBtn(
          icon: Icons.accessibility_new_rounded,
          label: 'Back',
          active: current == AnatomyViewMode.backOnly,
          onTap: () => onChanged(AnatomyViewMode.backOnly),
        ),
      ],
    );
  }
}

class _ModeBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _ModeBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.accentSoft : c.surfaceRaised,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? c.accent.withValues(alpha: 0.5) : c.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? c.accent : c.textMuted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? c.accent : c.textMuted,
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Fitness overview page — only reachable from the card on the stats page.
// ─────────────────────────────────────────────
class FitnessOverviewPage extends StatefulWidget {
  const FitnessOverviewPage({super.key});

  @override
  State<FitnessOverviewPage> createState() => _FitnessOverviewPageState();
}

class _FitnessOverviewPageState extends State<FitnessOverviewPage> {
  String _selectedUnit = 'Recovery';
  AnatomyViewMode _anatomyViewMode = AnatomyViewMode.frontOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isRecovery = _selectedUnit == 'Recovery';
    // Single figure fills most of the screen width, capped for tablets.
    final figureWidth = (MediaQuery.sizeOf(context).width - 40).clamp(
      220.0,
      380.0,
    );

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        title: const Text('Fitness Overview'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            UnitToggle(
              leftLabel: 'Recovery',
              rightLabel: 'Balance',
              value: _selectedUnit,
              onChanged: (v) => setState(() => _selectedUnit = v),
              useMaxWidth: true,
            ),
            const SizedBox(height: 16),
            Text(
              isRecovery ? 'Recovery Overview:' : 'Balance Overview:',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isRecovery
                  ? 'See which muscles are ready to train again today.'
                  : 'How strong each muscle is compared with your own '
                        'average, from the last 8 weeks of lifts.',
              style: TextStyle(color: c.textSecondary, fontSize: 14),
            ),
            _legend(context, isRecovery: isRecovery),
            const SizedBox(height: 8),
            AnatomyView(
              isRecovery: isRecovery,
              viewMode: _anatomyViewMode,
              figureWidth: figureWidth,
              onViewModeChanged: (m) => setState(() => _anatomyViewMode = m),
            ),
            const SizedBox(height: 16),
            if (isRecovery)
              const _RecoveryDetails()
            else
              const _BalanceDetails(),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Balance details: score, per-muscle list, tips
// ─────────────────────────────────────────────
class _BalanceDetails extends StatefulWidget {
  const _BalanceDetails();

  @override
  State<_BalanceDetails> createState() => _BalanceDetailsState();
}

class _BalanceDetailsState extends State<_BalanceDetails> {
  @override
  void initState() {
    super.initState();
    MuscleRecoveryService.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    MuscleRecoveryService.changes.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  static String _deviationLabel(double d) {
    final pct = (d.abs() * 100).round();
    if (d.abs() <= kBalancedBand) return 'Balanced';
    return d < 0 ? '$pct% lagging' : '$pct% ahead';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final balance = currentMuscleBalance();
    final score = balance.score;
    final scoreColor = score == null
        ? c.textMuted
        : score >= 70
        ? kBalanceBalanced
        : score >= 50
        ? const Color(0xFFFFD600)
        : kBalanceAhead;
    // Furthest from balanced first.
    final muscles = balance.deviation.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final tips = balanceTips(balance);
    final noData = balance.noData;

    Widget card({required Widget child}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );

    TextStyle heading() => TextStyle(
      color: c.textPrimary,
      fontSize: 16,
      fontWeight: FontWeight.bold,
    );

    return Column(
      children: [
        // Score
        card(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Balance Score',
                      style: TextStyle(color: c.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      score?.toString() ?? '—',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      balance.scoreLabel,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: scoreColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      balance.hasEnoughData
                          ? '${balance.deviation.length} muscle groups scored'
                          : 'Log weighted lifts for $kMinScoredMuscles+ '
                                'muscle groups',
                      textAlign: TextAlign.end,
                      style: TextStyle(color: c.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (tips.isNotEmpty) ...[
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What to work on', style: heading()),
                const SizedBox(height: 8),
                for (final tip in tips)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1, right: 8),
                          child: Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 16,
                            color: c.accent,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            tip,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],

        if (muscles.isNotEmpty || noData.isNotEmpty) ...[
          const SizedBox(height: 12),
          card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Muscle breakdown', style: heading()),
                const SizedBox(height: 6),
                for (final e in muscles)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: balanceColor(e.value),
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.key.label,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          _deviationLabel(e.value),
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (noData.isNotEmpty) ...[
                  if (muscles.isNotEmpty) Divider(height: 20, color: c.border),
                  Text(
                    'No data yet: ${noData.map((m) => m.label).join(', ')}. '
                    'Log a weighted exercise for these to include them.',
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${kUnscoredMuscles.map((m) => m.label).join(' and ')} '
                  "aren't scored: core work is mostly bodyweight, which says "
                  'little about strength.',
                  style: TextStyle(color: c.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

Widget _legend(BuildContext context, {required bool isRecovery}) {
  final c = context.colors;
  if (isRecovery) {
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(right: 5),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Text(
          label,
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          item(kMuscleUntrained, 'Not trained'),
          item(kMuscleFatigued, 'Fatigued <30%'),
          item(kMuscleRecovering, 'Recovering 30–90%'),
          item(kMuscleRecovered, 'Recovered 90%+'),
        ],
      ),
    );
  }
  Widget label(String text) => Text(
    text,
    style: TextStyle(
      color: c.textSecondary,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    ),
  );
  Widget dot(Color color) => Container(
    width: 8,
    height: 8,
    margin: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Row(
          children: [
            dot(kBalanceLagging),
            label('Lagging'),
            const Spacer(),
            label('Balanced'),
            const Spacer(),
            label('Ahead'),
            dot(kBalanceAhead),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            gradient: LinearGradient(
              colors: const [
                kBalanceLagging,
                kBalanceBalanced,
                kBalanceBalanced,
                kBalanceAhead,
              ],
              // Solid green across the ±10% band, full colour at ±30%.
              stops: [
                _legendPos(-kFullColourAt),
                _legendPos(-kBalancedBand),
                _legendPos(kBalancedBand),
                _legendPos(kFullColourAt),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Labels centred under the points they name on the bar.
        LayoutBuilder(
          builder: (context, box) {
            const w = 48.0;
            Widget at(double deviation, String text) => Positioned(
              left: box.maxWidth * _legendPos(deviation) - w / 2,
              width: w,
              child: Center(child: label(text)),
            );
            final full = (kFullColourAt * 100).round();
            final band = (kBalancedBand * 100).round();
            return SizedBox(
              height: 16,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  at(-kFullColourAt, '−$full%'),
                  at(0, '±$band%'),
                  at(kFullColourAt, '+$full%'),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 5),
              decoration: const BoxDecoration(
                color: kBalanceNoData,
                shape: BoxShape.circle,
              ),
            ),
            label('No data yet / not scored'),
          ],
        ),
      ],
    ),
  );
}

/// Position (0–1) of a deviation on the legend bar, which spans ±50%.
double _legendPos(double deviation) =>
    ((deviation + _legendRange) / (2 * _legendRange)).clamp(0.0, 1.0);
const double _legendRange = 0.5;
