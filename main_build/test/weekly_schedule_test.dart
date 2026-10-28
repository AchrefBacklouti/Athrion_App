import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/Views/SharedWidgets/training_days_picker.dart';
import 'package:main_build/data/weekly_schedule.dart';
import 'package:main_build/data/workout_plans.dart';

WorkoutPlan plan(
  String title, {
  required List<String> days,
  List<String> names = const [],
  List<List<Map<String, dynamic>>> exercises = const [],
}) => WorkoutPlan(
  title: title,
  duration: '45 min',
  exercises: '',
  selectedDays: days,
  dayNames: names,
  dayExercises: exercises,
);

Map<String, dynamic> trained(DateTime date, String planTitle) => {
  'date': date,
  'sessions': [
    {'planTitle': planTitle, 'dayName': 'x'},
  ],
};

void main() {
  // Wednesday 2026-10-28.
  final today = DateTime(2026, 10, 28);

  final ppl = plan(
    'PPL',
    // Picked out of weekday order on purpose: day i ↔ selectedDays[i].
    days: ['Friday', 'Monday', 'Wednesday'],
    names: ['Legs', 'Push', 'Pull'],
    exercises: [
      [
        {'name': 'Squats', 'sets': '5', 'reps': '5'},
      ],
      [
        {'name': 'Bench Press', 'sets': '4', 'reps': '8'},
        {'name': 'Dips'},
      ],
      [
        {'name': 'Pull-ups', 'sets': '3', 'reps': ''},
      ],
    ],
  );

  List<List<String>> sessionNames(WeekSchedule week) => [
    for (final d in week.days) [for (final s in d.sessions) s.name],
  ];

  group('WeeklySchedule', () {
    test('builds Monday–Sunday of the current week', () {
      final week = WeeklySchedule.build(
        plans: [ppl],
        workoutDays: const [],
        today: today,
      );
      expect(week.days.map((d) => d.date.day), [26, 27, 28, 29, 30, 31, 1]);
      expect(week.days.first.weekday, 'Monday');
      expect(week.days.where((d) => d.isToday).single.date, today);
    });

    test('maps each plan day to its chosen weekday', () {
      final week = WeeklySchedule.build(
        plans: [ppl],
        workoutDays: const [],
        today: today,
      );
      expect(sessionNames(week), [
        ['Push'], // Mon
        [],
        ['Pull'], // Wed
        [],
        ['Legs'], // Fri
        [],
        [],
      ]);
      final monday = week.days[0].sessions.single;
      expect(monday.planTitle, 'PPL');
      expect(monday.exercises.map((e) => e.name), ['Bench Press', 'Dips']);
      expect(monday.exercises.first.prescription, '4 × 8');
      expect(monday.exercises.last.prescription, isNull);
      expect(
        week.days[2].sessions.single.exercises.single.prescription,
        '3 sets',
      );
    });

    test('shows every plan, stacking plans that share a day', () {
      final home = plan(
        'Home',
        days: ['Monday', 'Saturday'],
        names: ['Core', 'Cardio'],
      );
      final noDays = plan('No days', days: []);
      final week = WeeklySchedule.build(
        plans: [ppl, home, noDays],
        workoutDays: const [],
        today: today,
      );
      expect(week.plans.map((p) => p.title), ['PPL', 'Home']);
      expect(sessionNames(week), [
        ['Push', 'Core'],
        [],
        ['Pull'],
        [],
        ['Legs'],
        ['Cardio'],
        [],
      ]);
      expect(week.days[0].sessions.map((s) => s.planTitle), ['PPL', 'Home']);
    });

    test('unnamed days fall back to "Day N"', () {
      final week = WeeklySchedule.build(
        plans: [
          plan('Simple', days: ['Tuesday', 'Thursday']),
        ],
        workoutDays: const [],
        today: today,
      );
      expect(week.days[1].sessions.single.name, 'Day 1');
      expect(week.days[3].sessions.single.name, 'Day 2');
      expect(week.days[3].sessions.single.exercises, isEmpty);
    });

    test('marks days with a recorded workout as done', () {
      final days = WeeklySchedule.build(
        plans: [ppl],
        workoutDays: [
          trained(DateTime(2026, 10, 26), 'PPL'),
          trained(DateTime(2026, 10, 27), 'Other'),
          {'date': DateTime(2026, 10, 28), 'sessions': []},
        ],
        today: today,
      ).days;
      expect(days.map((d) => d.completed).toList(), [
        true,
        true, // trained on a rest day still counts
        false,
        false,
        false,
        false,
        false,
      ]);
    });

    test('no plans with days → empty week', () {
      final week = WeeklySchedule.build(
        plans: [plan('No days', days: [])],
        workoutDays: const [],
        today: today,
      );
      expect(week.plans, isEmpty);
      expect(week.days.every((d) => !d.isTrainingDay), isTrue);
    });
  });

  group('pickTrainingDays', () {
    const suggested = WorkoutPlan(
      title: 'Upper Lower',
      duration: '60 min',
      exercises: '',
      days: [
        WorkoutDay(label: 'Upper A', exercises: []),
        WorkoutDay(label: 'Lower A', exercises: []),
        WorkoutDay(label: 'Upper B', exercises: []),
      ],
    );

    /// Opens the picker; the returned future completes when it closes.
    Future<Future<List<String>?>> openPicker(
      WidgetTester tester,
      WorkoutPlan plan,
    ) async {
      late Future<List<String>?> result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => result = pickTrainingDays(context, plan),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('suggests spread-out days and maps sessions to them', (
      tester,
    ) async {
      final result = await openPicker(tester, suggested);

      expect(find.text('When will you train?'), findsOneWidget);
      expect(find.textContaining('3 sessions a week'), findsOneWidget);
      // Default Mon/Wed/Fri, shown next to each session.
      expect(find.text('Upper A'), findsOneWidget);
      expect(find.text('Lower A'), findsOneWidget);

      await tester.tap(find.text('Save plan'));
      await tester.pumpAndSettle();
      expect(await result, ['Monday', 'Wednesday', 'Friday']);
    });

    testWidgets('requires exactly one day per session, in week order', (
      tester,
    ) async {
      final result = await openPicker(tester, suggested);

      // Drop Monday → can't save with 2 of 3.
      await tester.tap(find.text('Mon').first);
      await tester.pump();
      expect(find.text('2/3 days'), findsOneWidget);
      await tester.tap(find.text('2/3 days'));
      await tester.pump();
      expect(find.text('When will you train?'), findsOneWidget);

      // Add Sunday, then try a 4th day — ignored while full.
      await tester.tap(find.text('Sun').first);
      await tester.pump();
      await tester.tap(find.text('Tue').first);
      await tester.pump();

      await tester.tap(find.text('Save plan'));
      await tester.pumpAndSettle();
      expect(await result, ['Wednesday', 'Friday', 'Sunday']);
    });

    testWidgets('cancel returns null', (tester) async {
      final result = await openPicker(tester, suggested);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });

    test('helpers', () {
      expect(planDayCount(suggested), 3);
      expect(planDayLabels(suggested), ['Upper A', 'Lower A', 'Upper B']);
      expect(defaultTrainingDays(2), ['Monday', 'Thursday']);
      expect(defaultTrainingDays(7), kWeekdays);
    });
  });
}
