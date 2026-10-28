/// Muscle groups shown on the anatomy silhouette.
///
/// [svgIds] are the element ids in face(_light).svg / back(_light).svg that
/// get coloured for this group. Some SVG ids are misspelled in the assets
/// (e.g. "schoulders", "abs_loiw") — keep them as-is.
enum MuscleGroup {
  chest('Chest', ['chest']),
  shoulders('Shoulders', ['schoulders', 'side dels']),
  biceps('Biceps', ['biceps']),
  triceps('Triceps', ['triceps']),
  forearms('Forearms', ['Forearms', 'forearms']),
  abs('Abs', ['abs_up', 'abs_loiw']),
  obliques('Obliques', ['obliques_left', 'obliques_right']),
  quads('Quads', [
    'vastus_medialis_left',
    'vastus_medialis_right',
    'vastus_literalis_left',
    'vastus_literalis_right',
    'femoris_left',
    'femoris_right',
    'satorius_left',
    'satorius_right',
    'ilio_left',
    'ilio_right',
  ]),
  // The front-view "abductor_*" shapes sit on the inner thigh (adductors).
  adductors('Adductors', [
    'abductor_left',
    'abductor_right',
    'adductor_left',
    'adductor_right',
  ]),
  abductors('Abductors', ['tensor_left', 'tensor_right']),
  hamstrings('Hamstrings', [
    'hams_down_left',
    'hams_down_right',
    'hams_sem_left ',
    'hams_sem_right',
    'semite_left',
    'semite_right',
    'semime_left',
    'semime_right',
  ]),
  glutes('Glutes', ['glutes']),
  calves('Calves', [
    'calves',
    'calf_back_left_left',
    'calf_back_left_right',
    'calf_back_right_left',
    'calf_back_right_right',
  ]),
  lats('Lats', ['lats']),
  traps('Traps', ['traps']),
  upperBack('Upper back', ['rhomboids']),
  // Not drawn on the current silhouette, but still tracked.
  lowerBack('Lower back', []);

  final String label;
  final List<String> svgIds;
  const MuscleGroup(this.label, this.svgIds);

  static MuscleGroup? byName(String name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

/// Primary and secondary muscles worked by one exercise.
class ExerciseMuscles {
  final Set<MuscleGroup> primary;
  final Set<MuscleGroup> secondary;
  const ExerciseMuscles(this.primary, this.secondary);

  bool get isEmpty => primary.isEmpty && secondary.isEmpty;
}

/// Resolves which muscles an exercise trains: first from the muscle lists
/// stored on the exercise (wger / free-exercise-db names), then from the
/// exercise name for plans that only carry `target: 'General'`.
class ExerciseMuscleResolver {
  ExerciseMuscleResolver._();

  // wger English names, wger Latin names and free-exercise-db names.
  static const Map<String, MuscleGroup> _muscleNames = {
    'chest': MuscleGroup.chest,
    'pectoralis major': MuscleGroup.chest,
    'shoulders': MuscleGroup.shoulders,
    'anterior deltoid': MuscleGroup.shoulders,
    'biceps': MuscleGroup.biceps,
    'biceps brachii': MuscleGroup.biceps,
    'brachialis': MuscleGroup.biceps,
    'triceps': MuscleGroup.triceps,
    'triceps brachii': MuscleGroup.triceps,
    'forearms': MuscleGroup.forearms,
    'abs': MuscleGroup.abs,
    'abdominals': MuscleGroup.abs,
    'rectus abdominis': MuscleGroup.abs,
    'obliquus externus abdominis': MuscleGroup.obliques,
    'obliques': MuscleGroup.obliques,
    'quads': MuscleGroup.quads,
    'quadriceps': MuscleGroup.quads,
    'quadriceps femoris': MuscleGroup.quads,
    'adductors': MuscleGroup.adductors,
    'abductors': MuscleGroup.abductors,
    'hamstrings': MuscleGroup.hamstrings,
    'biceps femoris': MuscleGroup.hamstrings,
    'glutes': MuscleGroup.glutes,
    'gluteus maximus': MuscleGroup.glutes,
    'calves': MuscleGroup.calves,
    'gastrocnemius': MuscleGroup.calves,
    'soleus': MuscleGroup.calves,
    'lats': MuscleGroup.lats,
    'latissimus dorsi': MuscleGroup.lats,
    'traps': MuscleGroup.traps,
    'trapezius': MuscleGroup.traps,
    'middle back': MuscleGroup.upperBack,
    'lower back': MuscleGroup.lowerBack,
  };

  // Name keyword rules, checked in order — more specific rules first
  // (e.g. "leg curl" before "curl", "split squat" before "squat").
  static const List<(List<String>, List<MuscleGroup>, List<MuscleGroup>)>
  _nameRules = [
    (
      ['romanian deadlift', 'rdl', 'stiff leg', 'good morning'],
      [MuscleGroup.hamstrings, MuscleGroup.glutes],
      [MuscleGroup.lowerBack],
    ),
    (
      ['deadlift'],
      [MuscleGroup.hamstrings, MuscleGroup.glutes, MuscleGroup.lowerBack],
      [MuscleGroup.quads, MuscleGroup.traps, MuscleGroup.forearms],
    ),
    (
      ['leg curl', 'hamstring curl', 'nordic'],
      [MuscleGroup.hamstrings],
      [MuscleGroup.calves],
    ),
    (
      ['split squat', 'lunge', 'step up', 'step-up'],
      [MuscleGroup.quads, MuscleGroup.glutes],
      [MuscleGroup.adductors, MuscleGroup.hamstrings],
    ),
    (
      ['squat', 'leg press'],
      [MuscleGroup.quads, MuscleGroup.glutes],
      [MuscleGroup.adductors, MuscleGroup.lowerBack],
    ),
    (['leg extension'], [MuscleGroup.quads], []),
    (
      ['hip thrust', 'glute bridge'],
      [MuscleGroup.glutes],
      [MuscleGroup.hamstrings],
    ),
    (['adduct'], [MuscleGroup.adductors], []),
    (['abduct'], [MuscleGroup.abductors], [MuscleGroup.glutes]),
    (['calf', 'calves'], [MuscleGroup.calves], []),
    (
      ['face pull', 'rear delt', 'reverse fly'],
      [MuscleGroup.shoulders, MuscleGroup.upperBack],
      [MuscleGroup.traps],
    ),
    (
      ['lateral raise', 'front raise', 'upright row'],
      [MuscleGroup.shoulders],
      [MuscleGroup.traps],
    ),
    (
      ['overhead press', 'shoulder press', 'military press', 'arnold press'],
      [MuscleGroup.shoulders],
      [MuscleGroup.triceps],
    ),
    (
      [
        'bench press',
        'chest press',
        'incline press',
        'incline db press',
        'incline dumbbell press',
        'decline press',
        'pec deck',
        'push up',
        'pushup',
        'fly',
      ],
      [MuscleGroup.chest],
      [MuscleGroup.triceps, MuscleGroup.shoulders],
    ),
    (
      ['dip'],
      [MuscleGroup.triceps, MuscleGroup.chest],
      [MuscleGroup.shoulders],
    ),
    (
      ['pull up', 'pull-up', 'pullup', 'chin up', 'chin-up', 'pulldown'],
      [MuscleGroup.lats],
      [MuscleGroup.biceps, MuscleGroup.upperBack],
    ),
    (
      ['row'],
      [MuscleGroup.lats, MuscleGroup.upperBack],
      [MuscleGroup.biceps, MuscleGroup.forearms],
    ),
    (['shrug'], [MuscleGroup.traps], [MuscleGroup.forearms]),
    (
      ['tricep', 'pushdown', 'skull crusher', 'skullcrusher', 'kickback'],
      [MuscleGroup.triceps],
      [],
    ),
    (['wrist', 'farmer'], [MuscleGroup.forearms], [MuscleGroup.traps]),
    (['curl'], [MuscleGroup.biceps], [MuscleGroup.forearms]),
    (
      ['hyperextension', 'back extension', 'superman'],
      [MuscleGroup.lowerBack],
      [MuscleGroup.glutes, MuscleGroup.hamstrings],
    ),
    (
      ['russian twist', 'side plank', 'woodchop'],
      [MuscleGroup.obliques],
      [MuscleGroup.abs],
    ),
    (
      ['crunch', 'sit up', 'sit-up', 'plank', 'leg raise', 'ab wheel'],
      [MuscleGroup.abs],
      [MuscleGroup.obliques],
    ),
  ];

  static ExerciseMuscles resolve(Map<String, dynamic> exercise) {
    final primary = _fromList(exercise['primaryMuscles']);
    final secondary = _fromList(exercise['secondaryMuscles'])
      ..removeAll(primary);
    if (primary.isNotEmpty) return ExerciseMuscles(primary, secondary);

    final byName = fromName(exercise['name']?.toString() ?? '');
    return ExerciseMuscles(
      byName.primary,
      {...byName.secondary, ...secondary}..removeAll(byName.primary),
    );
  }

  static ExerciseMuscles fromName(String name) {
    final n = ' ${name.toLowerCase().replaceAll(RegExp(r'[^a-z]+'), ' ')} ';
    for (final (keywords, primary, secondary) in _nameRules) {
      final hit = keywords.any((k) => n.contains(' ${k.replaceAll('-', ' ')}'));
      if (hit) return ExerciseMuscles(primary.toSet(), secondary.toSet());
    }
    return const ExerciseMuscles({}, {});
  }

  static Set<MuscleGroup> _fromList(dynamic raw) {
    final result = <MuscleGroup>{};
    if (raw is! List) return result;
    for (final item in raw) {
      final m = _muscleNames[item.toString().trim().toLowerCase()];
      if (m != null) result.add(m);
    }
    return result;
  }
}
