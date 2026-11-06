import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/weight_log_service.dart';

import 'log_weight_sheet.dart';

// ─────────────────────────────────────────────
// Scope enum
// ─────────────────────────────────────────────
enum GraphScope { month, threeMonths, sixMonths, year }

extension GraphScopeLabel on GraphScope {
  String get label => switch (this) {
    GraphScope.month => '1M',
    GraphScope.threeMonths => '3M',
    GraphScope.sixMonths => '6M',
    GraphScope.year => '1Y',
  };

  String get fullLabel => switch (this) {
    GraphScope.month => 'This Month',
    GraphScope.threeMonths => '3 Months',
    GraphScope.sixMonths => '6 Months',
    GraphScope.year => 'This Year',
  };
}

// ─────────────────────────────────────────────
// Exercise filter (Strength page only)
// ─────────────────────────────────────────────
class StrengthExercise {
  final String key;
  final String label;
  final Color color;
  const StrengthExercise({
    required this.key,
    required this.label,
    required this.color,
  });
}

const List<StrengthExercise> kStrengthExercises = [
  StrengthExercise(key: 'Overall', label: 'Overall', color: Color(0xFF80CBC4)),
  StrengthExercise(key: 'Bench', label: 'Bench', color: Color(0xFFc9a6f5)),
  StrengthExercise(key: 'Squat', label: 'Squat', color: Color(0xFF68c87a)),
  StrengthExercise(
    key: 'Deadlift',
    label: 'Deadlift',
    color: Color(0xFFf5a623),
  ),
];

StrengthExercise exerciseByKey(String key) => kStrengthExercises.firstWhere(
  (e) => e.key == key,
  orElse: () => kStrengthExercises.first,
);

// ─────────────────────────────────────────────
// Data model & generator
// ─────────────────────────────────────────────
class TrendDataPoint {
  final DateTime date;
  final double value;
  const TrendDataPoint({required this.date, required this.value});
}

// ─────────────────────────────────────────────
// Series
// ─────────────────────────────────────────────
const List<String> _mainLifts = ['bench', 'squat', 'deadlift'];

/// Weigh-ins needed before the bodyweight line switches to the trend.
const int kTrendMinPoints = 10;

double? _maxOf(Map<String, dynamic> day, String lift) {
  final raw = day['oneRepMaxes'];
  final v = raw is Map ? raw[lift] : null;
  return v is num && v > 0 ? v.toDouble() : null;
}

/// Estimated 1RM of [lift] on each workout day that has one.
List<TrendDataPoint> liftSeries(List<Map<String, dynamic>> days, String lift) =>
    [
      for (final day in days)
        if (_maxOf(day, lift) case final v?)
          TrendDataPoint(date: day['date'] as DateTime, value: v),
    ];

/// Estimated total (bench + squat + deadlift) on each day one of them was
/// trained. A lift keeps its last estimate until it's trained again (and
/// uses its first one before that), so the total only moves when a lift
/// does, instead of jumping between push, pull and leg days. Returns
/// session volume instead (flag true) when no main lift was logged.
(List<TrendDataPoint>, bool) overallStrengthSeries(
  List<Map<String, dynamic>> days,
) {
  final first = <String, double>{};
  for (final day in days) {
    for (final lift in _mainLifts) {
      if (_maxOf(day, lift) case final v?) first.putIfAbsent(lift, () => v);
    }
  }
  if (first.isEmpty) return (_volumeSeries(days), true);

  final current = Map.of(first);
  final points = <TrendDataPoint>[];
  for (final day in days) {
    var changed = false;
    for (final lift in first.keys) {
      if (_maxOf(day, lift) case final v?) {
        current[lift] = v;
        changed = true;
      }
    }
    if (!changed) continue;
    points.add(
      TrendDataPoint(
        date: day['date'] as DateTime,
        value: current.values.reduce((a, b) => a + b),
      ),
    );
  }
  return (points, false);
}

List<TrendDataPoint> _volumeSeries(List<Map<String, dynamic>> days) {
  final points = <TrendDataPoint>[];
  for (final day in days) {
    var value = 0.0;
    for (final s in (day['sessions'] as List?) ?? const []) {
      if (s is! Map) continue;
      for (final ex in (s['exercises'] as List?) ?? const []) {
        if (ex is Map) value += (ex['volume'] as num?)?.toDouble() ?? 0;
      }
    }
    // Days with only bodyweight or cardio work have no volume.
    if (value > 0) {
      points.add(TrendDataPoint(date: day['date'] as DateTime, value: value));
    }
  }
  return points;
}

/// Horizontal position (0–1) of each point, by date. A lone point sits in
/// the middle.
List<double> chartXFractions(List<TrendDataPoint> data) {
  if (data.length < 2) return [for (final _ in data) 0.5];
  final start = data.first.date;
  final span = data.last.date.difference(start).inHours;
  if (span <= 0) {
    return [for (var i = 0; i < data.length; i++) i / (data.length - 1)];
  }
  return [for (final d in data) d.date.difference(start).inHours / span];
}

/// Exponential moving average: the "trend weight" weight apps plot, so
/// water swings don't hide the real direction.
List<double> emaTrend(List<double> values, {double alpha = 0.2}) {
  if (values.isEmpty) return const [];
  // Start from the first few values, so one heavy first morning doesn't
  // skew the start of the line.
  final head = values.take(3);
  var t = head.reduce((a, b) => a + b) / head.length;
  return [for (final v in values) t += alpha * (v - t)];
}

// ─────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────
class TrendDetailPage extends StatefulWidget {
  final String title;
  final String unit;
  final Color accentColor;
  final IconData icon;

  const TrendDetailPage({
    super.key,
    required this.title,
    required this.unit,
    required this.accentColor,
    required this.icon,
  });

  @override
  State<TrendDetailPage> createState() => _TrendDetailPageState();
}

class _TrendDetailPageState extends State<TrendDetailPage>
    with SingleTickerProviderStateMixin {
  GraphScope _scope = GraphScope.month;
  String _exerciseKey = 'Overall';
  late AnimationController _animCtrl;
  late Animation<double> _anim;
  List<TrendDataPoint> _data = [];

  /// Smoothed values (bodyweight), same length as [_data], or null.
  List<double>? _trend;

  /// True when "Overall" fell back to volume (no main lifts logged).
  bool _overallIsVolume = false;
  int? _hoverIndex;

  bool get _isStrength => widget.title == 'Strength';
  bool get _isBodyweight => widget.title == 'Bodyweight';
  String? get _fontFamily =>
      Theme.of(context).textTheme.bodyMedium?.fontFamily;
  Color get _activeColor =>
      _isStrength ? exerciseByKey(_exerciseKey).color : widget.accentColor;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _anim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic);
    DailyTrackingService.workoutsChanged.addListener(_onDataChanged);
    WeightLogService.changes.addListener(_onDataChanged);
    _reload();
  }

  int get _scopeDays => switch (_scope) {
    GraphScope.month => 30,
    GraphScope.threeMonths => 90,
    GraphScope.sixMonths => 180,
    GraphScope.year => 365,
  };

  // A workout or weigh-in saved while this page is open shows up at once.
  void _onDataChanged() {
    if (mounted) _reload();
  }

  void _reload() {
    setState(() => _hoverIndex = null);

    if (_isBodyweight) {
      // Filtered by date (not by number of entries), works without an
      // account, one point per day.
      setState(() {
        _data = [
          for (final e in WeightLogService.history(days: _scopeDays))
            TrendDataPoint(date: e.date, value: e.weight),
        ];
        // Daily weight swings with water and food; with enough weigh-ins
        // the line shows the smoothed trend and the raw values as dots.
        _trend = _data.length >= kTrendMinPoints
            ? emaTrend([for (final d in _data) d.value])
            : null;
      });
      _animCtrl.forward(from: 0);
      return;
    }

    if (_isStrength) {
      final days = DailyTrackingService.getWorkoutDays(days: _scopeDays);
      final (points, isVolume) = _exerciseKey == 'Overall'
          ? overallStrengthSeries(days)
          : (liftSeries(days, _exerciseKey.toLowerCase()), false);
      setState(() {
        _data = points;
        _trend = null;
        _overallIsVolume = isVolume;
      });
    } else {
      setState(() {
        _data = [];
        _trend = null;
      });
    }
    _animCtrl.forward(from: 0);
  }

  /// Small line under the headline number saying what's plotted.
  String get _caption {
    if (_isBodyweight) {
      return _trend == null ? 'Weigh-ins' : 'Line: trend weight';
    }
    if (!_isStrength) return '';
    if (_exerciseKey != 'Overall') return 'Estimated 1RM';
    return _overallIsVolume
        ? 'Training volume per workout'
        : 'Est. 1RM total: bench + squat + deadlift';
  }

  @override
  void dispose() {
    DailyTrackingService.workoutsChanged.removeListener(_onDataChanged);
    WeightLogService.changes.removeListener(_onDataChanged);
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _onLogWeight() async {
    final saved = await showLogWeightSheet(context, accent: _activeColor);
    if (!saved || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Weight saved')));
  }

  double get _minVal => _data.isEmpty
      ? 0
      : _data.map((d) => d.value).reduce((a, b) => a < b ? a : b);
  double get _maxVal => _data.isEmpty
      ? 1
      : _data.map((d) => d.value).reduce((a, b) => a > b ? a : b);

  /// From the trend line when there is one, so a single heavy morning
  /// doesn't flip the sign.
  double get _change {
    if (_data.length < 2) return 0;
    final t = _trend;
    return t != null ? t.last - t.first : _data.last.value - _data.first.value;
  }

  String get _changeLabel {
    final c = _change;
    return '${c >= 0 ? '+' : ''}${c.toStringAsFixed(1)} ${widget.unit}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111015),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopBar(context),
            _buildHeroStats(),
            const SizedBox(height: 14),
            if (_isStrength) ...[
              _buildExerciseSelector(),
              const SizedBox(height: 10),
            ],
            _buildScopeSelector(),
            const SizedBox(height: 20),
            Expanded(child: _buildChart()),
            _buildXAxisLabels(),
            const SizedBox(height: 20),
            _buildStatRow(),
            if (_isBodyweight) ...[
              const SizedBox(height: 14),
              _buildLogWeightButton(),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Top bar ──────────────────────────────────
  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1f1b2e),
                border: Border.all(color: const Color(0xFF2e2a3e)),
              ),
              child: const Icon(
                Icons.arrow_back,
                color: Color(0xFFc9a6f5),
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Icon(widget.icon, color: _activeColor, size: 18),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _isStrength && _exerciseKey != 'Overall'
                  ? '${widget.title} · $_exerciseKey'
                  : widget.title,
              key: ValueKey(_exerciseKey),
              style: const TextStyle(
                color: Color(0xFFe8e0f5),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Hero numbers ─────────────────────────────
  Widget _buildHeroStats() {
    final bool hasData = _data.isNotEmpty;
    final current = _hoverIndex != null && _data.isNotEmpty
        ? _data[_hoverIndex!].value
        : (hasData ? _data.last.value : null);
    final isPos = _change >= 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: TextStyle(
                    // The theme's font (null = platform default).
                    fontFamily: _fontFamily,
                    color: _activeColor,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                  child: Text(
                    hasData
                        ? '${current!.toStringAsFixed(1)} ${widget.unit}'
                        : '—',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _caption.isEmpty
                      ? _scope.fullLabel
                      : '${_scope.fullLabel} · $_caption',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF7a6e90),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: (isPos ? Colors.greenAccent : Colors.redAccent).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (isPos ? Colors.greenAccent : Colors.redAccent)
                    .withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isPos ? Icons.trending_up : Icons.trending_down,
                  color: isPos ? Colors.greenAccent : Colors.redAccent,
                  size: 14,
                ),
                const SizedBox(width: 5),
                Text(
                  _changeLabel,
                  style: TextStyle(
                    color: isPos ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Exercise filter pills ─────────────────────
  Widget _buildExerciseSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: kStrengthExercises.map((ex) {
            final active = ex.key == _exerciseKey;
            return GestureDetector(
              onTap: () {
                setState(() => _exerciseKey = ex.key);
                _reload();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? ex.color.withValues(alpha: 0.15)
                      : const Color(0xFF1a1726),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active
                        ? ex.color.withValues(alpha: 0.7)
                        : const Color(0xFF2a2733),
                    width: active ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (active) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ex.color,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      ex.label,
                      style: TextStyle(
                        color: active ? ex.color : const Color(0xFF6a6080),
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Scope selector ───────────────────────────
  Widget _buildScopeSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFF1a1726),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF2a2733)),
        ),
        child: Row(
          children: GraphScope.values.map((s) {
            final active = s == _scope;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _scope = s);
                  _reload();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF2e2a42)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: active
                        ? Border.all(color: _activeColor.withValues(alpha: 0.4))
                        : null,
                  ),
                  child: Text(
                    s.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: active ? _activeColor : const Color(0xFF6a6080),
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Chart ────────────────────────────────────
  Widget _buildChart() {
    if (_data.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          height: 220,
          decoration: BoxDecoration(
            color: const Color(0xFF0f0d12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2a2733)),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                _isBodyweight
                    ? 'No weigh-ins in this period yet.\n'
                          'Tap "Log weight" to add one.'
                    : _isStrength && _exerciseKey != 'Overall'
                    ? 'No $_exerciseKey sets in this period yet.\n'
                          'Finish a workout with it (and tick your sets) '
                          'to see it here.'
                    : 'No workouts in this period yet.\n'
                          'Finish a workout and tick your sets to see '
                          'it here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _activeColor.withValues(alpha: 0.9)),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: AnimatedBuilder(
        animation: _anim,
        builder: (_, __) => GestureDetector(
          onTapDown: (d) => _onInteract(d.localPosition),
          onPanUpdate: (d) => _onInteract(d.localPosition),
          onPanEnd: (_) => setState(() => _hoverIndex = null),
          child: CustomPaint(
            painter: _ChartPainter(
              data: _data,
              trend: _trend,
              minSpan: _isStrength
                  ? _maxVal * 0.15
                  : _isBodyweight
                  ? (widget.unit == 'lbs' ? 6.6 : 3.0)
                  : 0,
              progress: _anim.value,
              accentColor: _activeColor,
              hoverIndex: _hoverIndex,
              minVal: _minVal,
              maxVal: _maxVal,
              unit: widget.unit,
              fontFamily: _fontFamily,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  void _onInteract(Offset pos) {
    if (_data.isEmpty) return;
    // Nearest point by date (points are spaced by date, not index).
    final width = (context.size?.width ?? 300) - 40;
    final at = (pos.dx / width).clamp(0.0, 1.0);
    final xs = chartXFractions(_data);
    var idx = 0;
    for (var i = 1; i < xs.length; i++) {
      if ((xs[i] - at).abs() < (xs[idx] - at).abs()) idx = i;
    }
    setState(() => _hoverIndex = idx);
  }

  // ── X-axis labels ────────────────────────────
  Widget _buildXAxisLabels() {
    if (_data.isEmpty) return const SizedBox.shrink();
    String fmt(DateTime d) {
      const m = [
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
      return '${m[d.month - 1]} ${d.day}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children:
            [
                  _data.first.date,
                  // Middle of the time span, where the middle label sits.
                  _data.first.date.add(
                    _data.last.date.difference(_data.first.date) ~/ 2,
                  ),
                  _data.last.date,
                ]
                .map(
                  (d) => Text(
                    fmt(d),
                    style: const TextStyle(
                      color: Color(0xFF5a5070),
                      fontSize: 10,
                    ),
                  ),
                )
                .toList(),
      ),
    );
  }

  // ── Log weight (Bodyweight page) ──────────────
  Widget _buildLogWeightButton() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: _onLogWeight,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text(
          'Log weight',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _activeColor,
          foregroundColor: const Color(0xFF111015),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ),
  );

  // ── Bottom stat strip ─────────────────────────
  Widget _buildStatRow() {
    if (_data.isEmpty) return const SizedBox.shrink();
    final avg =
        _data.map((d) => d.value).reduce((a, b) => a + b) / _data.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _StatChip(
            label: 'High',
            value: '${_maxVal.toStringAsFixed(1)} ${widget.unit}',
            color: Colors.greenAccent,
          ),
          const SizedBox(width: 10),
          _StatChip(
            label: 'Low',
            value: '${_minVal.toStringAsFixed(1)} ${widget.unit}',
            color: Colors.redAccent,
          ),
          const SizedBox(width: 10),
          _StatChip(
            label: 'Avg',
            value: '${avg.toStringAsFixed(1)} ${widget.unit}',
            color: _activeColor,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Chart painter
// ─────────────────────────────────────────────
class _ChartPainter extends CustomPainter {
  final List<TrendDataPoint> data;

  /// Smoothed values drawn as the line (raw values become faint dots).
  final List<double>? trend;

  /// Smallest value range the y axis shows, so small steps (one plate,
  /// a glass of water) don't fill the whole chart height.
  final double minSpan;
  final double progress;
  final Color accentColor;
  final int? hoverIndex;
  final double minVal;
  final double maxVal;
  final String unit;

  /// Font for the canvas-drawn labels (the ambient one).
  final String? fontFamily;

  const _ChartPainter({
    required this.data,
    this.trend,
    this.minSpan = 0,
    required this.progress,
    required this.accentColor,
    required this.hoverIndex,
    required this.minVal,
    required this.maxVal,
    required this.unit,
    this.fontFamily,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final range = math.max(maxVal - minVal, math.max(minSpan, 0.001));
    final mid = (maxVal + minVal) / 2;
    final pad = range * 0.1;
    final lo = mid - range / 2 - pad;
    final hi = mid + range / 2 + pad;
    final xs = chartXFractions(data);

    double y(double v) => size.height * (1 - (v - lo) / (hi - lo));
    // Spaced by date, so gaps (a missed week) look like gaps.
    Offset pt(int i) => Offset(size.width * xs[i], y(data[i].value));
    final line = trend;
    Offset linePt(int i) =>
        line == null ? pt(i) : Offset(size.width * xs[i], y(line[i]));

    final vis = ((data.length - 1) * progress).round() + 1;

    // Grid
    final grid = Paint()
      ..color = const Color(0xFF2a2733)
      ..strokeWidth = 1;
    for (int i = 1; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Y labels
    final ls = TextStyle(
      color: const Color(0xFF5a5070),
      fontSize: 10,
      fontFamily: fontFamily,
    );
    for (int i = 0; i <= 4; i++) {
      final frac = i / 4;
      final val = lo + (hi - lo) * (1 - frac);
      final tp = TextPainter(
        text: TextSpan(text: val.toStringAsFixed(1), style: ls),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, size.height * frac - 8));
    }

    // Raw weigh-ins under the trend line.
    if (line != null) {
      final raw = Paint()..color = accentColor.withValues(alpha: 0.35);
      for (int i = 0; i < vis; i++) {
        canvas.drawCircle(pt(i), 2.2, raw);
      }
    }

    if (vis >= 2) {
      // Smooth path
      final path = Path()..moveTo(linePt(0).dx, linePt(0).dy);
      for (int i = 1; i < vis; i++) {
        final a = linePt(i - 1), b = linePt(i);
        final cx = (a.dx + b.dx) / 2;
        path.cubicTo(cx, a.dy, cx, b.dy, b.dx, b.dy);
      }

      // Fill
      final lastPt = linePt(vis - 1);
      canvas.drawPath(
        Path.from(path)
          ..lineTo(lastPt.dx, size.height)
          ..lineTo(linePt(0).dx, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [accentColor.withValues(alpha: 0.28), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );

      // Line
      canvas.drawPath(
        path,
        Paint()
          ..color = accentColor
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // A dot per point (skipped when they'd crowd into a line), so single
    // workouts and sparse data are visible.
    if (line == null && data.length <= 60) {
      final fill = Paint()..color = accentColor;
      final hole = Paint()..color = const Color(0xFF111015);
      final r = data.length == 1 ? 6.0 : 3.5;
      for (int i = 0; i < vis; i++) {
        canvas.drawCircle(pt(i), r, fill);
        canvas.drawCircle(pt(i), r * 0.45, hole);
      }
    }

    // Hover scrubber
    if (hoverIndex != null && hoverIndex! < vis) {
      final p = pt(hoverIndex!);

      // Dashed line
      final dash = Paint()
        ..color = accentColor.withValues(alpha: 0.4)
        ..strokeWidth = 1;
      for (double y = 0; y < size.height; y += 8) {
        canvas.drawLine(
          Offset(p.dx, y),
          Offset(p.dx, (y + 4).clamp(0, size.height)),
          dash,
        );
      }

      canvas.drawCircle(
        p,
        10,
        Paint()..color = accentColor.withValues(alpha: 0.15),
      );
      canvas.drawCircle(p, 5, Paint()..color = accentColor);
      canvas.drawCircle(p, 3, Paint()..color = Colors.white);

      // Tooltip
      final val = data[hoverIndex!].value;
      final d = data[hoverIndex!].date;
      const mo = [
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
      final lbl =
          '${mo[d.month - 1]} ${d.day}   ${val.toStringAsFixed(1)} $unit';

      final tp = TextPainter(
        text: TextSpan(
          text: lbl,
          style: TextStyle(
            color: accentColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFamily: fontFamily,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const pd = 8.0;
      final bw = tp.width + pd * 2;
      final bh = tp.height + pd * 2;
      final bx = (p.dx - bw / 2).clamp(0.0, size.width - bw);
      final by = p.dy - bh - 14 < 0 ? p.dy + 14 : p.dy - bh - 14;

      final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, by, bw, bh),
        const Radius.circular(6),
      );
      canvas.drawRRect(rr, Paint()..color = const Color(0xFF1f1b2e));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = accentColor.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      tp.paint(canvas, Offset(bx + pd, by + pd));
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.progress != progress ||
      old.hoverIndex != hoverIndex ||
      old.data != data ||
      old.accentColor != accentColor ||
      old.trend != trend;
}

// ─────────────────────────────────────────────
// Stat chip
// ─────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1726),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2a2733)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF6a6080), fontSize: 10),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}
