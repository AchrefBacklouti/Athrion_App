import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:main_build/Models/exercise.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/SharedWidgets/anatomy_svg.dart';

/// An exercise's picture: the body silhouette with the muscles it trains
/// lit up (main muscles bright, helpers dimmer). Works for every exercise,
/// offline, in the app's own style. Shows both views when the box is wide,
/// otherwise the side where the main muscles are. Exercises without muscles
/// (runs, walks, warm-ups) get a cardio or training card instead.
class ExerciseMuscleMap extends StatefulWidget {
  const ExerciseMuscleMap({
    super.key,
    required this.name,
    required this.muscles,
  });

  /// From a plan exercise map (`name`, `primaryMuscles`, `secondaryMuscles`).
  factory ExerciseMuscleMap.fromMap(
    Map<String, dynamic> exercise, {
    Key? key,
  }) => ExerciseMuscleMap(
    key: key,
    name: exercise['name']?.toString() ?? '',
    muscles: ExerciseMuscleResolver.resolve(exercise),
  );

  /// From an exercise in the library.
  factory ExerciseMuscleMap.fromExercise(Exercise exercise, {Key? key}) =>
      ExerciseMuscleMap.fromMap({
        'name': exercise.name,
        'primaryMuscles': exercise.target.split(', '),
        'secondaryMuscles': exercise.secondaryMuscles,
      }, key: key);

  final String name;
  final ExerciseMuscles muscles;

  @override
  State<ExerciseMuscleMap> createState() => _ExerciseMuscleMapState();
}

/// The web address of an exercise's photo in a plan exercise map, if it has
/// one: `imageUrl`, `gifUrl`, or the first of `images`. Older saves kept
/// only the file name, which can't be turned back into an address.
String? exercisePhotoUrl(Map<String, dynamic> exercise) {
  final images = exercise['images'];
  for (final candidate in [
    exercise['imageUrl'],
    exercise['gifUrl'],
    if (images is List && images.isNotEmpty) images.first,
  ]) {
    final url = candidate?.toString().trim() ?? '';
    if (url.startsWith('https://') || url.startsWith('http://')) return url;
  }
  return null;
}

/// A plan exercise's picture: the photo the user attached (`imagePath` or
/// `imageAsset`), otherwise its muscle map. With [showPhoto] (detail views),
/// the library photo comes before the muscle map, as a form reference.
class ExercisePicture extends StatelessWidget {
  const ExercisePicture({
    super.key,
    required this.exercise,
    this.showPhoto = false,
  });

  final Map<String, dynamic> exercise;
  final bool showPhoto;

  @override
  Widget build(BuildContext context) {
    final map = ExerciseMuscleMap.fromMap(exercise);
    final imagePath = exercise['imagePath']?.toString() ?? '';
    if (imagePath.isNotEmpty) {
      return Image.file(
        File(imagePath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => map,
      );
    }
    final imageAsset = exercise['imageAsset']?.toString() ?? '';
    if (imageAsset.isNotEmpty) {
      return Image.asset(
        imageAsset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => map,
      );
    }
    final photo = showPhoto ? exercisePhotoUrl(exercise) : null;
    if (photo != null) return ExercisePhoto(url: photo, fallback: map);
    return map;
  }
}

/// An exercise's library photo with its credit (wger photos are CC BY-SA).
/// Shows [fallback] while loading and if the photo can't be loaded.
class ExercisePhoto extends StatelessWidget {
  const ExercisePhoto({super.key, required this.url, required this.fallback});

  final String url;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          url,
          fit: BoxFit.cover,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : fallback,
          errorBuilder: (_, _, _) => fallback,
        ),
        if (url.contains('wger.de'))
          Positioned(
            right: 6,
            bottom: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'Photo: wger.de · CC BY-SA',
                  style: TextStyle(color: Colors.white70, fontSize: 10),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Aspect ratios of the front and back figures.
const double _frontAspect = 195 / 285;
const double _backAspect = 191 / 281;

class _ExerciseMuscleMapState extends State<ExerciseMuscleMap> {
  _Figures? _figures;
  String? _loadingKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final background = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(c.surfaceRaised, c.accent, 0.18)!, c.surface],
      ),
    );

    if (widget.muscles.isEmpty) {
      return DecoratedBox(
        decoration: background,
        child: _IconCard(name: widget.name),
      );
    }

    final style = _MapStyle.of(context);
    final key = style.keyFor(widget.muscles);
    final cached = _MapCache.figures(key);
    if (cached != null) {
      _figures = cached;
    } else if (_loadingKey != key) {
      _loadingKey = key;
      _MapCache.load(key, style, widget.muscles).then((figures) {
        if (mounted && _loadingKey == key) setState(() => _figures = figures);
      });
    }
    final figures = _figures;

    return DecoratedBox(
      decoration: background,
      child: figures == null
          ? const SizedBox.expand()
          : LayoutBuilder(
              builder: (context, box) {
                final ratio = box.maxWidth / box.maxHeight;
                final wide = ratio > 1.15;
                final pad = (box.biggest.shortestSide * 0.08).clamp(2.0, 16.0);
                Widget figure(String svg, double aspect) => AspectRatio(
                  aspectRatio: aspect,
                  child: SvgPicture.string(svg),
                );
                // In a squarish box a whole body is tiny, so zoom into the
                // half where the main muscles are.
                final zoom = !wide && ratio >= 0.85
                    ? _zoomFor(widget.muscles.primary)
                    : null;
                if (zoom != null) {
                  final svg = figures.backFirst ? figures.back : figures.front;
                  final aspect = figures.backFirst ? _backAspect : _frontAspect;
                  return Padding(
                    padding: EdgeInsets.all(pad),
                    child: FittedBox(
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment(0, zoom.y),
                          heightFactor: zoom.height,
                          child: SizedBox(
                            width: 200,
                            height: 200 / aspect,
                            child: SvgPicture.string(svg),
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: EdgeInsets.all(pad),
                  child: Center(
                    child: wide
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: figure(figures.front, _frontAspect),
                              ),
                              SizedBox(width: pad),
                              Flexible(
                                child: figure(figures.back, _backAspect),
                              ),
                            ],
                          )
                        : figures.backFirst
                        ? figure(figures.back, _backAspect)
                        : figure(figures.front, _frontAspect),
                  ),
                );
              },
            ),
    );
  }
}

const _lowerBody = {
  MuscleGroup.quads,
  MuscleGroup.hamstrings,
  MuscleGroup.glutes,
  MuscleGroup.calves,
  MuscleGroup.adductors,
  MuscleGroup.abductors,
};

/// Which part of the figure to show for [primary] muscles: the upper body
/// (shoulders to hips), the lower body (hips to feet), or null for the
/// whole figure when they're spread evenly. `y` is the [Alignment] of the
/// window and `height` its share of the figure.
({double y, double height})? _zoomFor(Set<MuscleGroup> primary) {
  final lower = primary.where(_lowerBody.contains).length;
  final upper = primary.length - lower;
  if (upper > lower) return (y: -0.62, height: 0.58);
  if (lower > upper) return (y: 1.0, height: 0.6);
  return null;
}

/// Colours and assets for the current theme.
class _MapStyle {
  const _MapStyle({
    required this.frontAsset,
    required this.backAsset,
    required this.primary,
    required this.secondary,
    required this.idle,
    required this.gap,
    required this.outline,
  });

  factory _MapStyle.of(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _MapStyle(
      frontAsset: dark
          ? 'assets/img/anatomy/face.svg'
          : 'assets/img/anatomy/face_light.svg',
      backAsset: dark
          ? 'assets/img/anatomy/back.svg'
          : 'assets/img/anatomy/back_light.svg',
      primary: c.accent,
      secondary: Color.lerp(c.surfaceRaised, c.accent, 0.5)!,
      idle: Color.lerp(c.surfaceRaised, c.textMuted, 0.3)!,
      gap: c.surface,
      outline: c.textMuted,
    );
  }

  final String frontAsset;
  final String backAsset;
  final Color primary;
  final Color secondary;
  final Color idle;
  final Color gap;
  final Color outline;

  String keyFor(ExerciseMuscles m) {
    String names(Set<MuscleGroup> s) =>
        (s.map((g) => g.name).toList()..sort()).join(',');
    return [
      frontAsset,
      for (final color in [primary, secondary, idle, gap, outline])
        color.toARGB32(),
      names(m.primary),
      names(m.secondary),
    ].join('|');
  }

  Map<MuscleGroup, Color> colorsFor(ExerciseMuscles m) => {
    for (final g in MuscleGroup.values)
      g: m.primary.contains(g)
          ? primary
          : m.secondary.contains(g)
          ? secondary
          : idle,
  };
}

class _Figures {
  const _Figures(this.front, this.back, {required this.backFirst});
  final String front;
  final String back;

  /// The back view shows more of the main muscles (single-figure boxes).
  final bool backFirst;
}

/// Coloured SVGs per muscle combination and theme, shared by every
/// thumbnail (most exercises share a handful of combinations).
class _MapCache {
  static final Map<String, _Figures> _done = {};
  static final Map<String, Future<_Figures>> _pending = {};
  static final Map<String, String> _raw = {};

  static _Figures? figures(String key) => _done[key];

  static Future<_Figures> load(
    String key,
    _MapStyle style,
    ExerciseMuscles muscles,
  ) {
    return _pending.putIfAbsent(key, () async {
      try {
        final colors = style.colorsFor(muscles);
        Future<String> paint(String asset) => buildColoredAnatomySvg(
          asset,
          colors,
          bgColor: style.gap,
          outlineColor: style.outline,
        );
        final front = await paint(style.frontAsset);
        final back = await paint(style.backAsset);
        final onFront = await _shownOn(style.frontAsset, muscles.primary);
        final onBack = await _shownOn(style.backAsset, muscles.primary);
        return _done[key] = _Figures(front, back, backFirst: onBack > onFront);
      } finally {
        _pending.remove(key);
      }
    });
  }

  /// How many of [groups] the SVG at [asset] draws.
  static Future<int> _shownOn(String asset, Set<MuscleGroup> groups) async {
    final svg = _raw[asset] ??= await rootBundle.loadString(asset);
    return groups
        .where((g) => g.svgIds.any((id) => svg.contains('id="$id"')))
        .length;
  }
}

/// For exercises that don't map to muscles: cardio gets a runner, the rest
/// a dumbbell.
class _IconCard extends StatelessWidget {
  const _IconCard({required this.name});
  final String name;

  static final _cardio = RegExp(
    r'run|walk|jog|sprint|cycl|bike|swim|row(ing)? machine|cardio|treadmill|'
    r'elliptical|burpee|jump|skip|climber|high knees|skater|hiit|zone|'
    r'warm-?up|cool-?down|stair',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cardio = _cardio.hasMatch(name);
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: Icon(
          cardio ? Icons.directions_run_rounded : Icons.fitness_center_rounded,
          size: (box.biggest.shortestSide * 0.42).clamp(14.0, 72.0),
          color: c.accent.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}
