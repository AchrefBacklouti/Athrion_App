import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/exercise_cache_service.dart';
import 'package:main_build/data/exercise_guides.dart';
import 'package:main_build/data/gemini_client.dart';

/// The coach couldn't write a guide for this name (not an exercise, or an
/// unusable reply).
class CoachGuideUnavailable implements Exception {
  const CoachGuideUnavailable();
}

/// Finds the best guide for an exercise and keeps the user's notes and the
/// guides the coach wrote, on the device.
///
/// A guide comes from, in order: the hand-written guides, the text saved
/// with the exercise (library exercises carry wger's), a guide the coach
/// wrote earlier, and the wger library on the device, matched by name.
class ExerciseGuideService {
  ExerciseGuideService._();

  static const String _boxName = 'exercise_guides';
  static const String _notePrefix = 'note:';
  static const String _coachPrefix = 'coach:';

  /// Longest note, in characters.
  static const int maxNoteLength = 300;

  static Future<void> init() async {
    if (!Hive.isBoxOpen(_boxName)) await Hive.openBox(_boxName);
  }

  /// Writes need the box (opened by [init] at startup).
  static Box get _box => Hive.box(_boxName);

  /// Reads tolerate a box that was never opened: no notes, no saved
  /// guides.
  static Box? get _readBox =>
      Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : null;

  static final Listenable _noChanges = Listenable.merge(const []);

  /// Fires when a note or a coach guide is saved.
  static Listenable get changes => _readBox?.listenable() ?? _noChanges;

  /// The best guide for a plan exercise ([exercise] needs at least `name`),
  /// or null when there is none yet.
  static ExerciseGuide? guideFor(Map<String, dynamic> exercise) {
    final name = exercise['name']?.toString() ?? '';
    return ExerciseGuides.builtInFor(name) ??
        _ownText(exercise) ??
        savedCoachGuide(name) ??
        libraryGuideFor(name);
  }

  /// Text that came with the exercise: the library's instructions, or a
  /// description or note from the plan.
  static ExerciseGuide? _ownText(Map<String, dynamic> exercise) {
    List<String> lines(dynamic raw) {
      final items = raw is List ? raw : [raw];
      return [
        for (final item in items)
          if (item != null)
            for (final line in item.toString().split(RegExp(r'\n+')))
              if (line.trim().isNotEmpty) line.trim(),
      ];
    }

    for (final field in ['instructions', 'description']) {
      final text = lines(exercise[field]);
      if (text.isNotEmpty) {
        return ExerciseGuide(steps: text, source: GuideSource.library);
      }
    }
    final notes = lines(exercise['notes']);
    if (notes.isNotEmpty) {
      return ExerciseGuide(steps: notes, source: GuideSource.plan);
    }
    return null;
  }

  // ── Library match ──────────────────────────────────────────────────────

  static List<_LibraryText>? _library;
  static DateTime? _libraryVersion;

  static List<_LibraryText> get _libraryTexts {
    final version = ExerciseCacheService.getLastUpdateTime();
    if (_library == null || version != _libraryVersion) {
      _libraryVersion = version;
      _library = [
        for (final e in ExerciseCacheService.cachedExercises())
          if (e.instructions.isNotEmpty)
            _LibraryText(e.name, exerciseGuideKey(e.name), e.instructions),
      ];
    }
    return _library!;
  }

  /// Forgets the library read from the device (tests change it).
  @visibleForTesting
  static void resetLibrary() => _library = null;

  /// wger's text for an exercise of the same name. A close name counts too
  /// ("Cable Lateral Raise" finds "Lateral Raises on Cable") when it has
  /// all the words of [name] and at most two more. With several, the
  /// closest name wins, then the longest text.
  static ExerciseGuide? libraryGuideFor(String name) {
    final key = exerciseGuideKey(name);
    if (key.isEmpty) return null;
    final words = key.split(' ').toSet();

    _LibraryText? best;
    var bestExtra = 3;
    for (final text in _libraryTexts) {
      if (!text.words.containsAll(words)) continue;
      final extra = text.words.length - words.length;
      // A one-word name ("Row") only matches exactly.
      if (extra > 0 && words.length < 2) continue;
      if (extra < bestExtra ||
          (extra == bestExtra && best != null && text.length > best.length)) {
        best = text;
        bestExtra = extra;
      }
    }
    if (best == null) return null;
    return ExerciseGuide(
      steps: best.steps,
      source: GuideSource.library,
      libraryName: best.name,
    );
  }

  // ── Coach ──────────────────────────────────────────────────────────────

  static const String _coachSystem =
      'You write short form guides for exercises in a gym app. '
      'Given an exercise name, return 3 to 5 steps in order, setup first, '
      'each one short plain sentence telling the user what to do, and 1 to '
      '3 common mistakes, each a short phrase. No markdown, no sets or '
      'reps, no warm-up advice, no disclaimers. If the name is not a real '
      'exercise, set known to false and leave the lists empty.';

  /// Sends the prompt to the model and returns its JSON reply. Tests
  /// replace it.
  static Future<String> Function(String prompt) callModel = _callGemini;

  static Future<String> _callGemini(String prompt) => GeminiClient.generateJson(
    system: _coachSystem,
    prompt: prompt,
    responseSchema: {
      'type': 'OBJECT',
      'properties': {
        'known': {'type': 'BOOLEAN'},
        'steps': {
          'type': 'ARRAY',
          'items': {'type': 'STRING'},
        },
        'avoid': {
          'type': 'ARRAY',
          'items': {'type': 'STRING'},
        },
      },
      'required': ['known', 'steps', 'avoid'],
    },
  );

  static final Map<String, Future<ExerciseGuide>> _asking = {};

  /// Asks the coach to write a guide for [name] and saves it, so each
  /// exercise is asked about once. Throws [CoachGuideUnavailable] when the
  /// coach can't, and [GeminiHttpError] (or a network error) when it can't
  /// be reached.
  static Future<ExerciseGuide> askCoach(String name) {
    final key = ExerciseGuides.storageKeyFor(name);
    return _asking.putIfAbsent(key, () async {
      try {
        final reply = await callModel('Exercise: ${exerciseBaseName(name)}');
        final guide = parseCoachReply(reply);
        await _box.put('$_coachPrefix$key', {
          'steps': guide.steps,
          'avoid': guide.avoid,
          'savedAt': DateTime.now().toIso8601String(),
        });
        return guide;
      } finally {
        _asking.remove(key);
      }
    });
  }

  /// Turns the coach's JSON reply into a guide, keeping at most 6 steps and
  /// 4 mistakes. Throws [CoachGuideUnavailable] if it isn't usable.
  @visibleForTesting
  static ExerciseGuide parseCoachReply(String reply) {
    Object? json;
    try {
      json = jsonDecode(reply);
    } on FormatException {
      throw const CoachGuideUnavailable();
    }
    if (json is! Map || json['known'] == false) {
      throw const CoachGuideUnavailable();
    }
    List<String> items(Object? raw, int max) => [
      if (raw is List)
        for (final item in raw)
          if (item is String && item.trim().isNotEmpty)
            item.replaceAll('**', '').trim(),
    ].take(max).toList();

    final steps = items(json['steps'], 6);
    if (steps.length < 2) throw const CoachGuideUnavailable();
    return ExerciseGuide(
      steps: steps,
      avoid: items(json['avoid'], 4),
      source: GuideSource.coach,
    );
  }

  /// The guide the coach wrote for [name] earlier, if any.
  static ExerciseGuide? savedCoachGuide(String name) {
    final saved = _readBox?.get(
      '$_coachPrefix${ExerciseGuides.storageKeyFor(name)}',
    );
    if (saved is! Map) return null;
    List<String> strings(Object? raw) =>
        raw is List ? raw.map((e) => e.toString()).toList() : const [];
    final steps = strings(saved['steps']);
    if (steps.isEmpty) return null;
    return ExerciseGuide(
      steps: steps,
      avoid: strings(saved['avoid']),
      source: GuideSource.coach,
    );
  }

  // ── Notes ──────────────────────────────────────────────────────────────

  /// The user's note for [name] ('' when none). Every name of the same
  /// exercise shares it.
  static String noteFor(String name) =>
      (_readBox?.get('$_notePrefix${ExerciseGuides.storageKeyFor(name)}')
          as String?) ??
      '';

  /// Saves the note for [name]; an empty one deletes it.
  static Future<void> saveNote(String name, String note) async {
    final key = '$_notePrefix${ExerciseGuides.storageKeyFor(name)}';
    final text = note.trim();
    if (text.isEmpty) {
      await _box.delete(key);
    } else {
      final clipped = text.length > maxNoteLength
          ? text.substring(0, maxNoteLength)
          : text;
      await _box.put(key, clipped);
    }
  }
}

class _LibraryText {
  _LibraryText(this.name, String key, this.steps)
    : words = key.split(' ').toSet(),
      length = steps.fold(0, (sum, s) => sum + s.length);

  final String name;
  final Set<String> words;
  final List<String> steps;
  final int length;
}
