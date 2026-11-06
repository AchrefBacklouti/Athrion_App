import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/data/daily_tracking_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Body measurements
//
// Tape measurements (cm) are a real, measured signal, used for three things:
// 1. Left/right asymmetry, flagged only above the tape's error and only when
//    it shows up in consecutive sessions.
// 2. Trends and proportions, with waist/hips alongside limbs so fat gain
//    isn't mistaken for muscle.
// 3. Calibrating the training-volume model (see training_stimulus.dart).
// ─────────────────────────────────────────────────────────────────────────────

enum Side { left, right }

enum MeasureSite {
  chest(
    'Chest',
    'Around the nipple line, arms relaxed at your sides, after a normal '
        'breath out.',
    {MuscleGroup.chest},
  ),
  shoulders(
    'Shoulders',
    'Around the widest point of both shoulders, arms relaxed.',
    {MuscleGroup.shoulders},
  ),
  waist(
    'Waist',
    'At the belly button, relaxed, after a normal breath out.',
    {},
  ),
  hips('Hips', 'Around the widest point of your glutes, feet together.', {}),
  armLeft(
    'Left arm',
    'Halfway between shoulder and elbow, arm hanging relaxed.',
    {MuscleGroup.biceps, MuscleGroup.triceps},
    limb: 'Arm',
    side: Side.left,
  ),
  armRight(
    'Right arm',
    'Halfway between shoulder and elbow, arm hanging relaxed.',
    {MuscleGroup.biceps, MuscleGroup.triceps},
    limb: 'Arm',
    side: Side.right,
  ),
  forearmLeft(
    'Left forearm',
    'Widest point below the elbow, hand open and relaxed.',
    {MuscleGroup.forearms},
    limb: 'Forearm',
    side: Side.left,
  ),
  forearmRight(
    'Right forearm',
    'Widest point below the elbow, hand open and relaxed.',
    {MuscleGroup.forearms},
    limb: 'Forearm',
    side: Side.right,
  ),
  thighLeft(
    'Left thigh',
    'Halfway between hip crease and kneecap, standing, weight on both feet.',
    {MuscleGroup.quads, MuscleGroup.hamstrings, MuscleGroup.adductors},
    limb: 'Thigh',
    side: Side.left,
  ),
  thighRight(
    'Right thigh',
    'Halfway between hip crease and kneecap, standing, weight on both feet.',
    {MuscleGroup.quads, MuscleGroup.hamstrings, MuscleGroup.adductors},
    limb: 'Thigh',
    side: Side.right,
  ),
  calfLeft(
    'Left calf',
    'Widest point of the calf, standing, weight on both feet.',
    {MuscleGroup.calves},
    limb: 'Calf',
    side: Side.left,
  ),
  calfRight(
    'Right calf',
    'Widest point of the calf, standing, weight on both feet.',
    {MuscleGroup.calves},
    limb: 'Calf',
    side: Side.right,
  ),
  wrist(
    'Wrist (optional)',
    'Just above the wrist bone. Used for frame size, measure once.',
    {},
  ),
  ankle(
    'Ankle (optional)',
    'Narrowest point above the ankle bone. Used for frame size.',
    {},
  );

  final String label;

  /// Where and how to measure, shown on the input page.
  final String hint;

  /// Muscles whose size this site reflects (for calibration).
  final Set<MuscleGroup> muscles;

  /// Shared name of a left/right pair, e.g. 'Arm'.
  final String? limb;
  final Side? side;

  const MeasureSite(
    this.label,
    this.hint,
    this.muscles, {
    this.limb,
    this.side,
  });

  static MeasureSite? byName(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// The steps that make measurements comparable over time.
const List<String> kMeasurementProtocol = [
  'Measure at the same time of day, ideally in the morning before eating.',
  'Keep muscles relaxed, not flexed.',
  'Tape level and snug on bare skin, without pressing in.',
  'Take each reading 2–3 times. The app averages them.',
];

/// One measuring session.
class BodyMeasurement {
  final DateTime date;

  /// Raw readings per site (1–3 each).
  final Map<MeasureSite, List<double>> readings;
  final double? bodyFatPercent;

  const BodyMeasurement({
    required this.date,
    required this.readings,
    this.bodyFatPercent,
  });

  /// Average reading per site.
  Map<MeasureSite, double> get values => {
    for (final e in readings.entries)
      if (e.value.isNotEmpty)
        e.key: e.value.reduce((a, b) => a + b) / e.value.length,
  };

  double? operator [](MeasureSite site) => values[site];

  Map<String, dynamic> toMap() => {
    'date': date.toIso8601String(),
    'sites': {for (final e in readings.entries) e.key.name: e.value},
    if (bodyFatPercent != null) 'bodyFat': bodyFatPercent,
  };

  static BodyMeasurement? fromMap(Map<dynamic, dynamic> map) {
    final date = DateTime.tryParse(map['date']?.toString() ?? '');
    if (date == null) return null;
    final readings = <MeasureSite, List<double>>{};
    final sites = map['sites'];
    if (sites is Map) {
      sites.forEach((k, v) {
        final site = MeasureSite.byName(k.toString());
        if (site == null || v is! List) return;
        final list = [
          for (final x in v)
            if (x is num && x > 0) x.toDouble(),
        ];
        if (list.isNotEmpty) readings[site] = list;
      });
    }
    return BodyMeasurement(
      date: date,
      readings: readings,
      bodyFatPercent: (map['bodyFat'] as num?)?.toDouble(),
    );
  }
}

class BodyMeasurementService {
  BodyMeasurementService._();

  static const String _boxName = 'body_measurements';
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void> init() async {
    await Hive.openBox<Map>(_boxName);
  }

  static Box<Map> get _box => Hive.box<Map>(_boxName);

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Saves a session on [date] (default: the tracking date), replacing any
  /// earlier session that day.
  static Future<void> save({
    required Map<MeasureSite, List<double>> readings,
    double? bodyFatPercent,
    DateTime? date,

    /// Marks generated sample data (see [removeMock]).
    bool mock = false,
  }) async {
    final d = date ?? DailyTrackingService.trackingDate;
    final day = DateTime(d.year, d.month, d.day);
    final cleaned = {
      for (final e in readings.entries)
        if (e.value.where((x) => x > 0).isNotEmpty)
          e.key: e.value.where((x) => x > 0).toList(),
    };
    await _box.put(
      _key(day),
      BodyMeasurement(
        date: day,
        readings: cleaned,
        bodyFatPercent: bodyFatPercent,
      ).toMap()..addAll({if (mock) 'mock': true}),
    );
    changes.value++;
  }

  static bool get hasMock => _box.values.any((v) => v['mock'] == true);

  /// True if the user saved any measurements of their own.
  static bool get hasReal => _box.values.any((v) => v['mock'] != true);

  /// True if a session (real or sample) is stored for [date].
  static bool hasSessionOn(DateTime date) =>
      _box.containsKey(_key(DateTime(date.year, date.month, date.day)));

  /// Deletes sample-data sessions.
  static Future<void> removeMock() => _removeWhere(mock: true);

  /// Deletes the user's own sessions, leaving only sample data.
  static Future<void> removeReal() => _removeWhere(mock: false);

  static Future<void> _removeWhere({required bool mock}) async {
    final keys = [
      for (final e in _box.toMap().entries)
        if ((e.value['mock'] == true) == mock) e.key,
    ];
    if (keys.isEmpty) return;
    await _box.deleteAll(keys);
    changes.value++;
  }

  /// Every session, oldest first.
  static List<BodyMeasurement> history() {
    if (!Hive.isBoxOpen(_boxName)) return const [];
    final list = [
      for (final v in _box.values)
        if (BodyMeasurement.fromMap(v) case final m?) m,
    ]..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }
}

// ─── Asymmetry ───────────────────────────────────────────────────────────────

/// Below this the difference is within tape error (≈0.5–1 cm on a limb).
const double kAsymmetryThreshold = 0.03;

/// Sessions in a row a difference must show up in before it is flagged.
const int kAsymmetrySessions = 2;

class AsymmetryFlag {
  final String limb;
  final Side largerSide;

  /// Latest difference as a fraction of the pair's average.
  final double difference;

  /// True once it showed up in [kAsymmetrySessions] sessions in a row;
  /// false means "seen once, measure again to confirm".
  final bool persistent;

  const AsymmetryFlag({
    required this.limb,
    required this.largerSide,
    required this.difference,
    required this.persistent,
  });
}

List<AsymmetryFlag> asymmetryFlags(List<BodyMeasurement> history) {
  final flags = <AsymmetryFlag>[];
  final limbs = {
    for (final s in MeasureSite.values)
      if (s.limb != null) s.limb!,
  };
  for (final limb in limbs) {
    final left = MeasureSite.values.firstWhere(
      (s) => s.limb == limb && s.side == Side.left,
    );
    final right = MeasureSite.values.firstWhere(
      (s) => s.limb == limb && s.side == Side.right,
    );
    // Newest first, only sessions with both sides.
    final diffs = <double>[];
    for (final m in history.reversed) {
      final l = m[left];
      final r = m[right];
      if (l == null || r == null) continue;
      diffs.add((l - r) / ((l + r) / 2));
      if (diffs.length == kAsymmetrySessions) break;
    }
    if (diffs.isEmpty || diffs.first.abs() < kAsymmetryThreshold) continue;
    final sameSide = diffs.every(
      (d) => d.abs() >= kAsymmetryThreshold && d.sign == diffs.first.sign,
    );
    flags.add(
      AsymmetryFlag(
        limb: limb,
        largerSide: diffs.first > 0 ? Side.left : Side.right,
        difference: diffs.first.abs(),
        persistent: sameSide && diffs.length == kAsymmetrySessions,
      ),
    );
  }
  return flags;
}

// ─── Trends ──────────────────────────────────────────────────────────────────

/// How far back trends look for their starting point.
const int kTrendWindowDays = 84; // 12 weeks

class SiteTrend {
  final double from;
  final double to;
  final DateTime fromDate;
  const SiteTrend(this.from, this.to, this.fromDate);

  double get change => to - from;
  double get percent => from == 0 ? 0 : change / from;
}

/// Change per site from its oldest reading in the last [kTrendWindowDays]
/// to its latest. Sites measured only once have no trend.
Map<MeasureSite, SiteTrend> measurementTrends(List<BodyMeasurement> history) {
  if (history.length < 2) return const {};
  final cutoff = history.last.date.subtract(
    const Duration(days: kTrendWindowDays),
  );
  final result = <MeasureSite, SiteTrend>{};
  for (final site in MeasureSite.values) {
    final points = [
      for (final m in history)
        if (!m.date.isBefore(cutoff) && m[site] != null) (m.date, m[site]!),
    ];
    if (points.length < 2) continue;
    result[site] = SiteTrend(points.first.$2, points.last.$2, points.first.$1);
  }
  return result;
}

/// Average change of a limb pair (or a single site), as a fraction.
double? _regionPercent(Map<MeasureSite, SiteTrend> trends, String limbOrSite) {
  final sites = [
    for (final s in MeasureSite.values)
      if (s.limb == limbOrSite || s.name == limbOrSite) ?trends[s],
  ];
  if (sites.isEmpty) return null;
  return sites.map((t) => t.percent).reduce((a, b) => a + b) / sites.length;
}

/// True when the waist grew at least as fast as the limbs, which suggests
/// the gains are partly fat.
bool limbGainsSuspect(Map<MeasureSite, SiteTrend> trends) {
  final waist = trends[MeasureSite.waist]?.percent;
  if (waist == null || waist <= 0) return false;
  final limbs = [
    for (final r in ['Arm', 'Thigh', 'Calf', 'chest'])
      ?_regionPercent(trends, r),
  ];
  if (limbs.isEmpty) return false;
  final avg = limbs.reduce((a, b) => a + b) / limbs.length;
  return avg > 0 && waist >= avg;
}

// ─── Proportions ─────────────────────────────────────────────────────────────

class Proportion {
  final String label;
  final double value;

  /// Same ratio at the trend start, if it was measured then.
  final double? previous;
  final String description;
  const Proportion(this.label, this.value, this.previous, this.description);
}

/// Height in cm from the profile, or null if it can't be trusted.
double? heightInCm(double? height, String? unit) {
  if (height == null || height <= 0) return null;
  final u = unit?.toLowerCase() ?? 'cm';
  final cm = u.startsWith('ft') && height < 10 ? height * 30.48 : height;
  return cm >= 100 && cm <= 250 ? cm : null;
}

double? _avgPair(BodyMeasurement m, String limb) {
  final v = [
    for (final s in MeasureSite.values)
      if (s.limb == limb) ?m[s],
  ];
  return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
}

/// (label, numerator, denominator, description)
typedef _RatioDef = (
  String,
  double? Function(BodyMeasurement),
  double? Function(BodyMeasurement),
  String,
);

/// Ratios from the latest session. Framed relative to the user's goal, not
/// as "ideal" values: the UI shows the direction of change.
List<Proportion> proportions(
  List<BodyMeasurement> history, {
  double? heightCm,
}) {
  if (history.isEmpty) return const [];
  final latest = history.last;
  final trends = measurementTrends(history);
  final start = trends.isEmpty
      ? null
      : history.firstWhere(
          (m) => !m.date.isBefore(
            trends.values
                .map((t) => t.fromDate)
                .reduce((a, b) => a.isBefore(b) ? a : b),
          ),
        );

  // Frame size: the most recent wrist/ankle reading, from any session.
  double? latestOf(MeasureSite s) {
    for (final m in history.reversed) {
      if (m[s] != null) return m[s];
    }
    return null;
  }

  final defs = <_RatioDef>[
    (
      'Shoulders : waist',
      (m) => m[MeasureSite.shoulders],
      (m) => m[MeasureSite.waist],
      'Upper-body width against the waist.',
    ),
    (
      'Chest : waist',
      (m) => m[MeasureSite.chest],
      (m) => m[MeasureSite.waist],
      'Chest size against the waist.',
    ),
    (
      'Arm : calf',
      (m) => _avgPair(m, 'Arm'),
      (m) => _avgPair(m, 'Calf'),
      'Upper arm against calf, both sides averaged.',
    ),
    if (heightCm != null)
      (
        'Waist : height',
        (m) => m[MeasureSite.waist],
        (_) => heightCm,
        'A health marker; lower usually means less belly fat.',
      ),
    if (latestOf(MeasureSite.wrist) case final wrist?)
      (
        'Arm : wrist',
        (m) => _avgPair(m, 'Arm'),
        (_) => wrist,
        'Arm size relative to your frame.',
      ),
    if (latestOf(MeasureSite.ankle) case final ankle?)
      (
        'Calf : ankle',
        (m) => _avgPair(m, 'Calf'),
        (_) => ankle,
        'Calf size relative to your frame.',
      ),
  ];

  double? ratio(BodyMeasurement m, _RatioDef d) {
    final a = d.$2(m);
    final b = d.$3(m);
    return a == null || b == null || b == 0 ? null : a / b;
  }

  return [
    for (final d in defs)
      if (ratio(latest, d) case final value?)
        Proportion(
          d.$1,
          value,
          start == null || identical(start, latest) ? null : ratio(start, d),
          d.$4,
        ),
  ];
}
