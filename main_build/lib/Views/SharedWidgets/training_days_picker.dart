import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/weekly_schedule.dart';
import 'package:main_build/data/workout_plans.dart';

/// Number of training days in [plan] (its custom days, else its suggested
/// days), capped at 7.
int planDayCount(WorkoutPlan plan) {
  final count = plan.dayExercises.isNotEmpty
      ? plan.dayExercises.length
      : (plan.days?.length ?? 0);
  return count.clamp(0, 7);
}

/// Session labels for [plan], one per day.
List<String> planDayLabels(WorkoutPlan plan) {
  final count = planDayCount(plan);
  return [
    for (var i = 0; i < count; i++)
      () {
        final custom = i < plan.dayNames.length ? plan.dayNames[i].trim() : '';
        if (custom.isNotEmpty) return custom;
        final suggested = plan.days != null && i < plan.days!.length
            ? plan.days![i].label.trim()
            : '';
        return suggested.isNotEmpty ? suggested : 'Day ${i + 1}';
      }(),
  ];
}

/// Evenly spread default days for [count] sessions a week.
List<String> defaultTrainingDays(int count) => switch (count) {
  <= 0 => const [],
  1 => const ['Monday'],
  2 => const ['Monday', 'Thursday'],
  3 => const ['Monday', 'Wednesday', 'Friday'],
  4 => const ['Monday', 'Tuesday', 'Thursday', 'Friday'],
  5 => const ['Monday', 'Tuesday', 'Wednesday', 'Friday', 'Saturday'],
  6 => kWeekdays.take(6).toList(),
  _ => kWeekdays,
};

/// Asks the user which weekdays they'll train [plan] on. Returns exactly one
/// weekday per plan day, Monday-first (day 1 → first picked day), or null
/// if they cancelled. Plans without days return an empty list unasked.
Future<List<String>?> pickTrainingDays(
  BuildContext context,
  WorkoutPlan plan,
) async {
  final count = planDayCount(plan);
  if (count == 0) return const [];
  final initial = plan.selectedDays.length == count
      ? plan.selectedDays
      : defaultTrainingDays(count);

  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TrainingDaysSheet(
      planTitle: plan.title,
      labels: planDayLabels(plan),
      initial: initial,
    ),
  );
}

class _TrainingDaysSheet extends StatefulWidget {
  const _TrainingDaysSheet({
    required this.planTitle,
    required this.labels,
    required this.initial,
  });

  final String planTitle;
  final List<String> labels;
  final List<String> initial;

  @override
  State<_TrainingDaysSheet> createState() => _TrainingDaysSheetState();
}

class _TrainingDaysSheetState extends State<_TrainingDaysSheet> {
  late final Set<String> _picked = {...widget.initial};

  int get _needed => widget.labels.length;

  List<String> get _ordered =>
      kWeekdays.where((d) => _picked.contains(d)).toList();

  void _toggle(String day) {
    setState(() {
      if (!_picked.remove(day) && _picked.length < _needed) _picked.add(day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ordered = _ordered;
    final ready = ordered.length == _needed;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'When will you train?',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.planTitle} has $_needed '
            '${_needed == 1 ? 'session' : 'sessions'} a week. '
            'Pick $_needed ${_needed == 1 ? 'day' : 'days'}.',
            style: TextStyle(color: c.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final day in kWeekdays)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _DayToggle(
                      label: day.substring(0, 3),
                      selected: _picked.contains(day),
                      // Full: only selected days can be tapped (to remove).
                      enabled: _picked.contains(day) || !ready,
                      onTap: () => _toggle(day),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _needed; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      i < ordered.length ? ordered[i].substring(0, 3) : '—',
                      style: TextStyle(
                        color: i < ordered.length ? c.accent : c.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward, size: 14, color: c.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: ready
                      ? () => Navigator.pop(context, ordered)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.background,
                  ),
                  child: Text(
                    ready ? 'Save plan' : '${ordered.length}/$_needed days',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.accent : c.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? c.accent : c.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? c.background
                : enabled
                ? c.textSecondary
                : c.textMuted.withValues(alpha: 0.5),
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
