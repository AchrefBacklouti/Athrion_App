import 'dart:async';

import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/exercise_info_sheet.dart';
import 'package:main_build/Views/SharedWidgets/exercise_muscle_map.dart';
import 'package:main_build/Views/main_app/workout/start_train.dart';
import 'package:main_build/data/exercise_guides.dart';
import 'package:main_build/data/workout_plans.dart';
import 'package:main_build/data/workout_progress_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';

class PlayPlanPage extends StatefulWidget {
  final WorkoutPlan plan;

  const PlayPlanPage({super.key, required this.plan});

  @override
  State<PlayPlanPage> createState() => _PlayPlanPageState();
}

class _PlayPlanPageState extends State<PlayPlanPage> {
  late final PageController _pageController;
  int _currentDay = 0;

  // dayIndex -> exerciseName -> {reps, kg, set1_reps, set1_kg, set1_rpe, ...}
  final Map<int, Map<String, Map<String, String>>> _exerciseInputs = {};

  late final List<Map<String, dynamic>> _resolvedDays;
  late final String _planProgressKey;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _resolvedDays = _buildResolvedDays();
    _planProgressKey = WorkoutProgressService.planKey(
      title: widget.plan.title,
      duration: widget.plan.duration,
      daysCount: _resolvedDays.length,
    );
    _loadSavedProgress();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _buildResolvedDays() {
    final List<Map<String, dynamic>> days = [];

    if (widget.plan.dayExercises.isNotEmpty) {
      for (
        var dayIndex = 0;
        dayIndex < widget.plan.dayExercises.length;
        dayIndex++
      ) {
        final dayName = dayIndex < widget.plan.dayNames.length
            ? widget.plan.dayNames[dayIndex]
            : 'Day ${dayIndex + 1}';

        final rawExercises = widget.plan.dayExercises[dayIndex];
        final List<Map<String, dynamic>> exercises = [];

        if (rawExercises is List) {
          for (final raw in rawExercises) {
            if (raw is Map) {
              exercises.add(Map<String, dynamic>.from(raw));
            }
          }
        }

        days.add({'name': dayName, 'exercises': exercises});
      }
      return days;
    }

    final durationInMinutes =
        int.tryParse(widget.plan.duration.split(' ').first) ?? 15;
    final fallbackDaysCount = (durationInMinutes / 5).ceil().clamp(1, 7);

    for (var dayIndex = 0; dayIndex < fallbackDaysCount; dayIndex++) {
      days.add({
        'name': 'Day ${dayIndex + 1}',
        'exercises': <Map<String, dynamic>>[
          {
            'name': 'Main Exercise ${dayIndex + 1}',
            'sets': '3',
            'reps': '8-12',
            'rest': '90 sec',
          },
          {
            'name': 'Accessory Exercise ${dayIndex + 1}',
            'sets': '3',
            'reps': '10-12',
            'rest': '60 sec',
          },
        ],
      });
    }

    return days;
  }

  void _goToDay(int newIndex) {
    if (newIndex < 0 || newIndex >= _resolvedDays.length) return;
    _pageController.animateToPage(
      newIndex,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _loadSavedProgress() {
    final saved = WorkoutProgressService.getPlanProgress(_planProgressKey);
    if (saved.isEmpty) return;

    if (!mounted) return;
    setState(() {
      _exerciseInputs
        ..clear()
        ..addAll(saved);
    });
  }

  Future<void> _persistProgress() async {
    try {
      await WorkoutProgressService.savePlanProgress(
        _planProgressKey,
        _exerciseInputs,
      );
    } catch (error) {
      debugPrint('Failed to save workout progress: $error');
    }
  }

  Future<void> _startTrainingForDay(int dayIndex) async {
    final day = _resolvedDays[dayIndex];
    final dayName = day['name'] as String;
    final exercises = day['exercises'] as List<Map<String, dynamic>>;

    if (exercises.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No exercises found for this day.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final currentDayInputs = _exerciseInputs[dayIndex] ?? {};

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => StartTrainPage(
          planTitle: widget.plan.title,
          dayName: dayName,
          dayNumber: dayIndex + 1,
          exercises: exercises,
          initialInputs: currentDayInputs,
        ),
      ),
    );

    if (!mounted || result == null) return;

    final completed = result['completed'] == true;
    final incoming = result['inputs'];
    final normalized = <String, Map<String, String>>{};
    if (incoming is Map) {
      for (final entry in incoming.entries) {
        if (entry.value is! Map) continue;

        final fields = Map<String, dynamic>.from(entry.value as Map);
        final normalizedFields = <String, String>{
          for (final field in fields.entries)
            field.key.toString(): field.value?.toString() ?? '',
          'reps': fields['reps']?.toString().trim().isNotEmpty == true
              ? fields['reps'].toString()
              : '1',
          'kg': fields['kg']?.toString().trim().isNotEmpty == true
              ? fields['kg'].toString()
              : '1',
        };
        normalized[entry.key.toString()] = normalizedFields;
      }
    } else {
      normalized.addAll(currentDayInputs);
    }

    if (result['currentExercise'] is num && !completed) {
      normalized['__meta__'] = {
        'currentExercise': (result['currentExercise'] as num)
            .toInt()
            .toString(),
      };
    } else {
      normalized.remove('__meta__');
    }

    // Always keep the latest reps/kg so the next session starts from them.
    setState(() {
      _exerciseInputs[dayIndex] = normalized;
    });
    await _persistProgress();

    if (completed) {
      // Stats are updated without blocking the UI; the graphs and the
      // muscle map pick them up as soon as they're written.
      unawaited(
        _recordCompletedWorkout(
          dayName: dayName,
          exercises: exercises,
          durationSeconds: (result['durationSeconds'] as num?)?.toInt() ?? 0,
          inputs: Map<String, Map<String, String>>.from(normalized)
            ..remove('__meta__'),
        ),
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          completed
              ? 'Workout saved. Your stats are updating.'
              : 'Progress saved. Pick up where you left off anytime.',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _recordCompletedWorkout({
    required String dayName,
    required List<Map<String, dynamic>> exercises,
    required int durationSeconds,
    required Map<String, Map<String, String>> inputs,
  }) async {
    try {
      await DailyTrackingService.recordWorkout(
        planTitle: widget.plan.title,
        dayName: dayName,
        durationSeconds: durationSeconds,
        inputs: inputs,
        planExercises: exercises,
        planCategory: widget.plan.category?.name,
      );
      await MuscleRecoveryService.recordWorkout(
        exercises: exercises,
        inputs: inputs,
      );
    } catch (error) {
      debugPrint('Failed to record workout stats: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final daysCount = _resolvedDays.length;
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;
    final palette =
        theme.extension<CorelyColors>() ??
        (isDarkMode ? AppTheme.darkColors : AppTheme.lightColors);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        title: Text(plan.title, style: TextStyle(color: palette.textPrimary)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Workout Days',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  'Day ${_currentDay + 1}/$daysCount',
                  style: TextStyle(color: palette.textMuted, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _DayArrowButton(
                  icon: Icons.chevron_left,
                  enabled: _currentDay > 0,
                  onTap: () => _goToDay(_currentDay - 1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: Center(
                      child: Text(
                        _resolvedDays[_currentDay]['name'] as String,
                        style: TextStyle(
                          color: palette.accent,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _DayArrowButton(
                  icon: Icons.chevron_right,
                  enabled: _currentDay < daysCount - 1,
                  onTap: () => _goToDay(_currentDay + 1),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _startTrainingForDay(_currentDay),
                icon: const Icon(Icons.play_circle_fill_rounded),
                label: Text(
                  _hasSavedTrainingProgress(_currentDay)
                      ? 'Continue Training'
                      : 'Start Training Mode',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.background,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: daysCount,
                onPageChanged: (index) {
                  setState(() {
                    _currentDay = index;
                  });
                },
                itemBuilder: (context, dayIndex) {
                  final day = _resolvedDays[dayIndex];
                  final exercises =
                      day['exercises'] as List<Map<String, dynamic>>;

                  return ListView.separated(
                    itemCount: exercises.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, exerciseIndex) {
                      final exercise = exercises[exerciseIndex];
                      final rawName =
                          (exercise['name']?.toString() ?? 'Exercise').trim();
                      // Built-in plans write the sets into the name
                      // ("Bench Press 4×5"); AI and custom plans store them.
                      final split = splitExerciseName(rawName);
                      final sets = exercise['sets']?.toString() ?? '';
                      final reps = exercise['reps']?.toString() ?? '';
                      final prescription = sets.isNotEmpty && reps.isNotEmpty
                          // "3 × 30 sec" for timed work, "3 sets × 10 reps" otherwise.
                          ? (RegExp('[a-zA-Z]').hasMatch(reps)
                                ? '$sets × $reps'
                                : '$sets sets × $reps reps')
                          : split.prescription;
                      return Material(
                        color: palette.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: palette.border),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => showExerciseInfoSheet(context, exercise),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ExerciseThumb(exercise: exercise),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        split.name,
                                        style: TextStyle(
                                          color: palette.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (prescription != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          prescription,
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                      ExerciseNoteBuilder(
                                        name: rawName,
                                        builder: (context, note) => note.isEmpty
                                            ? const SizedBox.shrink()
                                            : Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 6,
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .sticky_note_2_outlined,
                                                      size: 14,
                                                      color: palette.accent,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Text(
                                                        note,
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: palette
                                                              .textSecondary,
                                                          fontSize: 12.5,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 20,
                                  color: palette.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _hasSavedTrainingProgress(int dayIndex) {
    final meta = _exerciseInputs[dayIndex]?['__meta__'];
    return meta?['currentExercise'] != null;
  }
}

class _DayArrowButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _DayArrowButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<CorelyColors>() ??
        (theme.brightness == Brightness.dark
            ? AppTheme.darkColors
            : AppTheme.lightColors);

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: enabled
              ? palette.accent.withValues(alpha: 0.16)
              : palette.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: enabled
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: Icon(icon, color: enabled ? palette.accent : palette.textMuted),
      ),
    );
  }
}

/// A photo the user attached to the exercise, otherwise its muscle map.
class _ExerciseThumb extends StatelessWidget {
  final Map<String, dynamic> exercise;

  const _ExerciseThumb({required this.exercise});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 44,
        height: 44,
        child: ExercisePicture(exercise: exercise),
      ),
    );
  }
}
