import 'package:main_build/data/daily_tracking_service.dart';

/// Main lifts tracked by estimated 1RM: (key in `oneRepMaxes`, label).
const List<(String, String)> kMainLifts = [
  ('bench', 'Bench press'),
  ('squat', 'Squat'),
  ('deadlift', 'Deadlift'),
];

/// One point per workout day with an estimate for [lift].
List<(DateTime, double)> liftHistory(String lift, {required int days}) => [
  for (final day in DailyTrackingService.getWorkoutDays(days: days))
    if ((day['oneRepMaxes'] as Map?)?[lift] case final num v when v > 0)
      (day['date'] as DateTime, v.toDouble()),
];

class LiftProgress {
  final String label;
  final double first;
  final double last;

  /// Number of days with an estimate in the period.
  final int points;
  const LiftProgress(this.label, this.first, this.last, this.points);

  double get change => last - first;
}

/// Change in each main lift's estimated 1RM over the last [days].
/// Lifts with no data in the period are left out.
List<LiftProgress> liftProgress({int days = 30}) => [
  for (final (key, label) in kMainLifts)
    if (liftHistory(key, days: days) case final h when h.isNotEmpty)
      LiftProgress(label, h.first.$2, h.last.$2, h.length),
];

/// Percentage change of the summed main-lift 1RMs over [days], from lifts
/// with at least two data points; null without enough data.
double? strengthChangePercent({int days = 30}) {
  final usable = liftProgress(days: days).where((p) => p.points >= 2);
  if (usable.isEmpty) return null;
  final first = usable.fold(0.0, (s, p) => s + p.first);
  final last = usable.fold(0.0, (s, p) => s + p.last);
  return first == 0 ? null : (last / first - 1) * 100;
}
