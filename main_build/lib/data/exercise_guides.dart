import 'package:main_build/data/exercise_guide_data.dart';

/// Where a guide's text came from; the info sheet credits it accordingly.
enum GuideSource {
  /// Hand-written for the app (exercise_guide_data.dart).
  builtIn,

  /// The wger exercise library (CC BY-SA).
  library,

  /// Written by the AI coach on request and saved on the device.
  coach,

  /// Text that came with the plan itself.
  plan,
}

/// How to do an exercise: [steps] in order and the usual mistakes to
/// [avoid].
class ExerciseGuide {
  const ExerciseGuide({
    required this.steps,
    this.avoid = const [],
    required this.source,
    this.libraryName,
  });

  final List<String> steps;
  final List<String> avoid;
  final GuideSource source;

  /// For library text found by name: the library exercise it belongs to.
  final String? libraryName;

  /// Hand-written and coach guides are numbered steps; library and plan
  /// text is prose split into paragraphs.
  bool get numbered =>
      source == GuideSource.builtIn || source == GuideSource.coach;
}

// "Bench Press 4×5", "Squat 3×3–5", "Curl 3 x 12 reps"
final _setsReps = RegExp(
  r'^(.*?\S)\s+(\d+\s*[×xX]\s*\d+(?:\s*[–-]\s*\d+)?(?:\s*reps?)?)\s*$',
);
// "Jump Squats 40 s / 20 s rest"
final _workRest = RegExp(
  r'^(.*?\S)\s+(\d+\s*s(?:ec)?\s*/\s*\d+\s*s(?:ec)?(?:\s*rest)?)\s*$',
);

/// Splits a plan exercise into its name and the prescription written after
/// it: "Bench Press 4×5" → ("Bench Press", "4×5"). Steps written as
/// sentences ("5 min brisk walk warm-up") come back whole.
({String name, String? prescription}) splitExerciseName(String raw) {
  final text = raw.trim();
  for (final pattern in [_setsReps, _workRest]) {
    final match = pattern.firstMatch(text);
    if (match != null) {
      return (name: match.group(1)!, prescription: match.group(2));
    }
  }
  return (name: text, prescription: null);
}

/// The exercise name without the sets and reps written after it.
String exerciseBaseName(String raw) => splitExerciseName(raw).name;

const _dropWords = {'left', 'right', 'the'};

const _synonyms = {
  'db': 'dumbbell',
  'dumbell': 'dumbbell',
  'bb': 'barbell',
  'kb': 'kettlebell',
  'calve': 'calf',
  'flye': 'fly',
  'pushup': 'push up',
  'pullup': 'pull up',
  'chinup': 'chin up',
  'situp': 'sit up',
  'stepup': 'step up',
  'pressup': 'press up',
  'pressdown': 'pushdown',
};

String _singular(String w) {
  if (w == 'ups') return 'up';
  if (w.length <= 3) return w;
  if (w.endsWith('sses')) return w.substring(0, w.length - 2);
  if (w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (RegExp(r'(ch|sh|x)es$').hasMatch(w)) return w.substring(0, w.length - 2);
  if (w.endsWith('ss') || w.endsWith('us') || w.endsWith('is')) return w;
  if (w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}

/// The form of an exercise name used to look it up: lower case, without
/// the prescription, brackets, sides or plurals, with abbreviations spelled
/// out. "Incline DB Press 3×8", "Incline Dumbbell Presses" and "incline
/// dumbbell press (left)" all become "incline dumbbell press".
String exerciseGuideKey(String raw) {
  final text = exerciseBaseName(raw)
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r"['’]s\b"), 's')
      .replaceAll('&', ' and ');
  final words = <String>[];
  for (final word in text.split(RegExp(r'[^a-z0-9]+'))) {
    if (word.isEmpty || _dropWords.contains(word)) continue;
    final singular = _singular(word);
    words.addAll((_synonyms[singular] ?? singular).split(' '));
  }
  return words.join(' ');
}

/// Looks up the hand-written guides.
class ExerciseGuides {
  ExerciseGuides._();

  static Map<String, GuideEntry>? _index;

  /// Every name and alias, by lookup key.
  static Map<String, GuideEntry> get index => _index ??= {
    for (final entry in kGuideEntries)
      for (final name in [entry.name, ...entry.aliases])
        exerciseGuideKey(name): entry,
  };

  /// The guide written for exactly this exercise (by name or alias).
  static GuideEntry? entryFor(String name) => index[exerciseGuideKey(name)];

  /// The guide for [name]: written for it, or for the kind of plan step it
  /// is ("5 min brisk walk warm-up").
  static GuideEntry? find(String name) {
    final exact = entryFor(name);
    if (exact != null) return exact;
    final text = name.trim();
    for (final guide in kPatternGuides) {
      if (guide.pattern.hasMatch(text)) return guide.entry;
    }
    return null;
  }

  static ExerciseGuide? builtInFor(String name) {
    final entry = find(name);
    if (entry == null) return null;
    return ExerciseGuide(
      steps: entry.steps,
      avoid: entry.avoid,
      source: GuideSource.builtIn,
    );
  }

  /// The key notes and coach guides are saved under. Names of the same
  /// hand-written exercise share one ("Bench Press 4×5" and "Barbell Bench
  /// Press"), so a note follows the exercise from plan to plan.
  static String storageKeyFor(String name) {
    final entry = entryFor(name);
    return exerciseGuideKey(entry?.name ?? name);
  }
}
