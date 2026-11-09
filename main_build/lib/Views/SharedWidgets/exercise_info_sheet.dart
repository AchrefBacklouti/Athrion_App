import 'package:flutter/material.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/exercise_muscle_map.dart';
import 'package:main_build/data/exercise_guide_service.dart';
import 'package:main_build/data/exercise_guides.dart';
import 'package:main_build/data/gemini_client.dart';

/// Opens an exercise's info sheet: its picture, the muscles it works, how
/// to do it and the user's notes. [exercise] is a plan exercise map.
Future<void> showExerciseInfoSheet(
  BuildContext context,
  Map<String, dynamic> exercise,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ExerciseInfoSheet(exercise: exercise),
  );
}

class ExerciseInfoSheet extends StatelessWidget {
  const ExerciseInfoSheet({super.key, required this.exercise});

  final Map<String, dynamic> exercise;

  /// "4×5" from the name, or the plan's sets and reps.
  String? get _prescription {
    final split = splitExerciseName(exercise['name']?.toString() ?? '');
    if (split.prescription != null) return split.prescription;
    final sets = exercise['sets']?.toString().trim() ?? '';
    final reps = exercise['reps']?.toString().trim() ?? '';
    if (sets.isNotEmpty && reps.isNotEmpty) return '$sets × $reps';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = exerciseBaseName(exercise['name']?.toString() ?? '');
    final muscles = ExerciseMuscleResolver.resolve(exercise).primary;
    final prescription = _prescription;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.54),
            blurRadius: 18,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 220,
                  child: ExercisePicture(exercise: exercise, showPhoto: true),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Exercise' : name,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (prescription != null || muscles.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (prescription != null)
                              _Chip(
                                icon: Icons.repeat_rounded,
                                text: prescription,
                              ),
                            if (muscles.isNotEmpty)
                              _Chip(
                                icon: Icons.accessibility_new_rounded,
                                text: muscles.map((m) => m.label).join(' · '),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      ExerciseGuideSection(exercise: exercise),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: Material(
              color: Colors.black.withValues(alpha: 0.6),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(7),
                  child: Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How to do the exercise (or a button to ask the coach when there's no
/// guide yet), followed by the user's notes.
class ExerciseGuideSection extends StatefulWidget {
  const ExerciseGuideSection({super.key, required this.exercise});

  final Map<String, dynamic> exercise;

  @override
  State<ExerciseGuideSection> createState() => _ExerciseGuideSectionState();
}

class _ExerciseGuideSectionState extends State<ExerciseGuideSection> {
  ExerciseGuide? _guide;
  bool _asking = false;
  String? _error;

  String get _name => widget.exercise['name']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _guide = ExerciseGuideService.guideFor(widget.exercise);
  }

  @override
  void didUpdateWidget(ExerciseGuideSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise['name'] != widget.exercise['name']) {
      _guide = ExerciseGuideService.guideFor(widget.exercise);
      _error = null;
    }
  }

  Future<void> _askCoach() async {
    setState(() {
      _asking = true;
      _error = null;
    });
    String? error;
    ExerciseGuide? guide;
    try {
      guide = await ExerciseGuideService.askCoach(_name);
    } on CoachGuideUnavailable {
      error =
          "The coach doesn't know this one. You can still write your own "
          'notes below.';
    } on GeminiHttpError catch (e) {
      error = e.keyRejected
          ? "The coach can't connect: the app's Gemini key was rejected."
          : 'The coach is busy right now. Try again in a moment.';
    } on StateError {
      error = "The coach isn't set up: the app has no Gemini key.";
    } catch (_) {
      error = "Couldn't reach the coach. Check your connection and try again.";
    }
    if (!mounted) return;
    setState(() {
      _asking = false;
      _error = error;
      if (guide != null) _guide = guide;
    });
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guide;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('How to do it'),
        const SizedBox(height: 10),
        if (guide != null) ..._guideBody(context, guide) else _noGuide(context),
        const SizedBox(height: 22),
        ExerciseNotes(name: _name),
      ],
    );
  }

  List<Widget> _guideBody(BuildContext context, ExerciseGuide guide) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final warn = dark ? Colors.orange.shade300 : Colors.orange.shade800;
    final bodyStyle = TextStyle(
      color: c.textPrimary.withValues(alpha: 0.9),
      fontSize: 14,
      height: 1.4,
    );

    return [
      for (final (i, step) in guide.steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: guide.numbered
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(step, style: bodyStyle)),
                  ],
                )
              : Text(step, style: bodyStyle),
        ),
      if (guide.avoid.isNotEmpty) ...[
        const SizedBox(height: 6),
        const _SectionTitle('Watch out for'),
        const SizedBox(height: 10),
        for (final mistake in guide.avoid)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: warn,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(mistake, style: bodyStyle)),
              ],
            ),
          ),
      ],
      if (_credit(guide) case final credit?) ...[
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(credit.$1, size: 14, color: c.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                credit.$2,
                style: TextStyle(color: c.textMuted, fontSize: 12, height: 1.3),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  (IconData, String)? _credit(ExerciseGuide guide) {
    switch (guide.source) {
      case GuideSource.builtIn:
        return null;
      case GuideSource.library:
        final matched = guide.libraryName;
        final ownName = exerciseBaseName(_name).toLowerCase();
        return (
          Icons.menu_book_rounded,
          matched != null && matched.toLowerCase() != ownName
              ? 'From the wger exercise library (CC BY-SA), written for '
                    '"$matched", the closest match.'
              : 'From the wger exercise library (CC BY-SA).',
        );
      case GuideSource.coach:
        return (
          Icons.auto_awesome_rounded,
          'Written by Corely AI. If something feels off, trust a trainer '
              'over the app.',
        );
      case GuideSource.plan:
        return (Icons.description_outlined, 'From the plan.');
    }
  }

  Widget _noGuide(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "There's no guide for this exercise yet. The coach can write one "
            'in a few seconds, and it stays saved on your phone.',
            style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (_asking)
            Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Asking the coach…',
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: _askCoach,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Ask the coach'),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.accent,
                side: BorderSide(color: c.accent.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            Text(
              error,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Rebuilds with the user's note for [name] whenever notes change.
class ExerciseNoteBuilder extends StatelessWidget {
  const ExerciseNoteBuilder({
    super.key,
    required this.name,
    required this.builder,
  });

  final String name;
  final Widget Function(BuildContext context, String note) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ExerciseGuideService.changes,
      builder: (context, _) =>
          builder(context, ExerciseGuideService.noteFor(name)),
    );
  }
}

/// The user's note for an exercise, with a way to add, edit or delete it.
class ExerciseNotes extends StatelessWidget {
  const ExerciseNotes({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExerciseNoteBuilder(
      name: name,
      builder: (context, note) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('My notes'),
          const SizedBox(height: 10),
          Material(
            color: note.isEmpty
                ? Colors.transparent
                : c.accent.withValues(alpha: 0.08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: note.isEmpty
                    ? c.border
                    : c.accent.withValues(alpha: 0.35),
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => editExerciseNote(context, name),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      note.isEmpty
                          ? Icons.edit_note_rounded
                          : Icons.sticky_note_2_outlined,
                      size: 20,
                      color: note.isEmpty ? c.textMuted : c.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        note.isEmpty
                            ? 'Add a note: seat height, grip, cues…'
                            : note,
                        style: TextStyle(
                          color: note.isEmpty ? c.textMuted : c.textPrimary,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ),
                    if (note.isNotEmpty)
                      Icon(Icons.edit_rounded, size: 16, color: c.textMuted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the note editor for [name]. Saving an empty note deletes it.
Future<void> editExerciseNote(BuildContext context, String name) {
  return showDialog<void>(
    context: context,
    builder: (_) => _NoteDialog(name: name),
  );
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.name});

  final String name;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final String _initial = ExerciseGuideService.noteFor(widget.name);
  late final TextEditingController _controller = TextEditingController(
    text: _initial,
  );
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String text) async {
    setState(() => _saving = true);
    await ExerciseGuideService.saveNote(widget.name, text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = exerciseBaseName(widget.name);
    return AlertDialog(
      backgroundColor: c.surface,
      title: Text(
        title.isEmpty ? 'My note' : 'My note · $title',
        style: TextStyle(color: c.textPrimary, fontSize: 18),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        maxLength: ExerciseGuideService.maxNoteLength,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(color: c.textPrimary),
        decoration: InputDecoration(
          hintText:
              'e.g. Seat on 4, thumbs around the bar, pause at the bottom',
          hintStyle: TextStyle(color: c.textMuted),
          filled: true,
          fillColor: c.inputFill,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        if (_initial.isNotEmpty)
          TextButton(
            onPressed: _saving ? null : () => _save(''),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: c.textMuted)),
        ),
        ElevatedButton(
          onPressed: _saving ? null : () => _save(_controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: c.background,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.colors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: c.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
