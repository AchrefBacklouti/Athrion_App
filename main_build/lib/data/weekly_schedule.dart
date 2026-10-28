import 'package:main_build/data/workout_plans.dart';

const List<String> kWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// One exercise as shown in the week view.
class ScheduledExercise {
  final String name;
  final String? sets;
  final String? reps;
  const ScheduledExercise(this.name, {this.sets, this.reps});

  /// e.g. "4 × 8", or null if the plan doesn't say.
  String? get prescription {
    if (sets == null || sets!.isEmpty) return null;
    if (reps == null || reps!.isEmpty) return '$sets sets';
    return '$sets × $reps';
  }
}

/// One plan day scheduled on a weekday.
class ScheduledSession {
  final String planTitle;

  /// Plan day label (e.g. "Push A").
  final String name;
  final List<ScheduledExercise> exercises;

  const ScheduledSession({
    required this.planTitle,
    required this.name,
    required this.exercises,
  });
}

class ScheduledDay {
  final DateTime date;
  final bool isToday;

  /// Sessions from every plan scheduled on this weekday (empty = rest day).
  final List<ScheduledSession> sessions;

  /// A workout was recorded on this date (any plan).
  final bool completed;

  const ScheduledDay({
    required this.date,
    required this.isToday,
    required this.sessions,
    required this.completed,
  });

  bool get isTrainingDay => sessions.isNotEmpty;
  String get weekday => kWeekdays[date.weekday - 1];
}

class WeekSchedule {
  /// Plans that have training days, in saved order.
  final List<WorkoutPlan> plans;

  /// Monday → Sunday of the current week.
  final List<ScheduledDay> days;

  const WeekSchedule({required this.plans, required this.days});
}

/// Builds the current week from every plan's chosen training days and the
/// workout history.
class WeeklySchedule {
  WeeklySchedule._();

  /// [plans] in saved order. [workoutDays] as returned by
  /// `DailyTrackingService.getWorkoutDays` (each has `date` and `sessions`).
  static WeekSchedule build({
    required List<WorkoutPlan> plans,
    required List<Map<String, dynamic>> workoutDays,
    required DateTime today,
  }) {
    final scheduled = plans.where((p) => p.selectedDays.isNotEmpty).toList();
    final day0 = DateTime(today.year, today.month, today.day);
    final monday = DateTime(
      day0.year,
      day0.month,
      day0.day - (day0.weekday - 1),
    );

    final completedDates = {
      for (final d in workoutDays)
        if ((d['sessions'] as List?)?.isNotEmpty ?? false)
          _key(d['date'] as DateTime),
    };

    final days = [
      for (var i = 0; i < 7; i++)
        () {
          final date = DateTime(monday.year, monday.month, monday.day + i);
          return ScheduledDay(
            date: date,
            isToday: _key(date) == _key(day0),
            sessions: [
              for (final plan in scheduled)
                if (_sessionFor(plan, date) case final session?) session,
            ],
            completed: completedDates.contains(_key(date)),
          );
        }(),
    ];
    return WeekSchedule(plans: scheduled, days: days);
  }

  /// Day i of a plan is trained on selectedDays[i].
  static ScheduledSession? _sessionFor(WorkoutPlan plan, DateTime date) {
    final index = plan.selectedDays.indexOf(kWeekdays[date.weekday - 1]);
    if (index < 0) return null;
    final name = index < plan.dayNames.length
        ? plan.dayNames[index].trim()
        : '';
    return ScheduledSession(
      planTitle: plan.title,
      name: name.isNotEmpty ? name : 'Day ${index + 1}',
      exercises: _exercisesAt(plan, index),
    );
  }

  static List<ScheduledExercise> _exercisesAt(WorkoutPlan plan, int index) {
    if (index >= plan.dayExercises.length) return const [];
    final raw = plan.dayExercises[index];
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map && (e['name']?.toString().trim().isNotEmpty ?? false))
          ScheduledExercise(
            e['name'].toString().trim(),
            sets: e['sets']?.toString(),
            reps: e['reps']?.toString(),
          ),
    ];
  }

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
