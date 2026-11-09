/// Hand-written form guides for the exercises in the built-in plans and the
/// ones the AI coach names most often.
///
/// Every guide follows the same shape: 3–5 short steps, setup first, then
/// 1–3 common mistakes. Keep that shape when adding one; the tests check it,
/// and that every exercise in the built-in plans has a guide.
library;

/// One hand-written guide: the exercise's [name], the other names it goes by
/// ([aliases]), how to do it ([steps]) and what usually goes wrong ([avoid]).
class GuideEntry {
  const GuideEntry(
    this.name, {
    this.aliases = const [],
    required this.steps,
    required this.avoid,
  });

  final String name;
  final List<String> aliases;
  final List<String> steps;
  final List<String> avoid;
}

/// A guide for plan steps that are written as sentences rather than
/// exercise names ("5 min brisk walk warm-up", "× 3 rounds").
class PatternGuide {
  PatternGuide(String pattern, this.entry)
    : pattern = RegExp(pattern, caseSensitive: false);

  final RegExp pattern;
  final GuideEntry entry;
}

const List<GuideEntry> kGuideEntries = [
  // ── Chest ──────────────────────────────────────────────────────────────
  GuideEntry(
    'Bench Press',
    aliases: [
      'Barbell Bench Press',
      'Flat Bench Press',
      'Flat Barbell Bench Press',
    ],
    steps: [
      'Lie on the bench with your eyes under the bar and your feet flat on the floor.',
      'Grip the bar slightly wider than shoulder width, then pull your shoulder blades back and down.',
      'Lower the bar under control to your lower chest, elbows about 45° from your sides.',
      'Press up and slightly back until your arms are straight over your shoulders.',
    ],
    avoid: [
      'Bouncing the bar off your chest.',
      'Lifting your hips off the bench.',
      'Going heavy without a spotter or safety pins.',
    ],
  ),
  GuideEntry(
    'Incline Bench Press',
    aliases: ['Incline Barbell Bench Press', 'Incline Barbell Press'],
    steps: [
      'Set the bench to 30–45° and lie back with your eyes under the bar.',
      'Grip slightly wider than shoulder width and pull your shoulder blades back and down.',
      'Lower the bar to your upper chest, just below your collarbones.',
      'Press straight up until your arms are straight over your shoulders.',
    ],
    avoid: [
      'A bench steeper than 45°, which turns it into a shoulder press.',
      'Bouncing the bar off your chest.',
      'Flaring your elbows straight out to the sides.',
    ],
  ),
  GuideEntry(
    'Incline DB Press',
    aliases: [
      'Incline Dumbbell Press',
      'Incline Dumbbell Bench Press',
      'Incline DB Bench Press',
    ],
    steps: [
      'Set the bench to 30–45°, sit back and kick the dumbbells up to your shoulders one knee at a time.',
      'Hold them over your chest, palms facing forward, shoulder blades pulled back.',
      'Lower them to the sides of your upper chest until you feel a stretch.',
      'Press up and slightly together until your arms are straight.',
    ],
    avoid: [
      'Letting your elbows drop far below the bench.',
      'Arching your lower back off the bench.',
      'Clanking the dumbbells together at the top.',
    ],
  ),
  GuideEntry(
    'Dumbbell Press',
    aliases: [
      'Dumbbell Bench Press',
      'DB Bench Press',
      'Flat Dumbbell Press',
      'Flat Dumbbell Bench Press',
      'DB Press',
    ],
    steps: [
      'Sit on a flat bench, then lie back and bring the dumbbells to your chest using your knees.',
      'Hold them over your chest, palms facing forward, shoulder blades pulled back.',
      'Lower them to the sides of your chest, elbows about 45° from your body.',
      'Press back up until your arms are straight.',
    ],
    avoid: [
      'Lowering the dumbbells so far your shoulders roll forward.',
      'Flaring your elbows straight out.',
      'Dropping the dumbbells at the end of a set instead of bringing them to your chest first.',
    ],
  ),
  GuideEntry(
    'Close-Grip Bench Press',
    aliases: ['Close Grip Bench', 'Narrow Grip Bench Press', 'CGBP'],
    steps: [
      'Lie on the bench and grip the bar about shoulder width.',
      'Pull your shoulder blades back and down.',
      'Lower the bar to your lower chest with your elbows tucked close to your sides.',
      'Press back up until your arms are straight.',
    ],
    avoid: [
      'A grip so narrow it bends your wrists.',
      'Letting your elbows flare out.',
      'Bouncing the bar off your chest.',
    ],
  ),
  GuideEntry(
    'Cable Fly',
    aliases: [
      'Cable Flye',
      'Cable Crossover',
      'Cable Chest Fly',
      'Standing Cable Fly',
    ],
    steps: [
      'Set both pulleys at shoulder height or a little higher and take a handle in each hand.',
      'Step forward into a split stance with a slight bend in your elbows.',
      'Bring your hands together in front of your chest in a wide hugging arc, then squeeze.',
      'Let your arms open slowly until you feel a stretch across your chest.',
    ],
    avoid: [
      'Bending and straightening your elbows, which turns it into a press.',
      'Going so heavy your shoulders roll forward.',
      'Letting the cables snap your arms back.',
    ],
  ),
  GuideEntry(
    'Dumbbell Fly',
    aliases: ['DB Fly', 'Dumbbell Flye', 'Flat Dumbbell Fly', 'Chest Fly'],
    steps: [
      'Lie on a flat bench holding dumbbells over your chest, palms facing each other.',
      'Keep a slight, fixed bend in your elbows.',
      'Open your arms out wide in an arc until you feel a stretch in your chest.',
      'Squeeze your chest to bring the dumbbells back up along the same arc.',
    ],
    avoid: [
      'Lowering past the point where you feel a stretch.',
      'Straightening your arms fully under load.',
      'Going heavy: this is a stretch-and-squeeze movement.',
    ],
  ),
  GuideEntry(
    'Pec Deck',
    aliases: ['Machine Fly', 'Pec Deck Fly', 'Chest Fly Machine'],
    steps: [
      'Set the seat so the handles are at chest height.',
      'Sit tall with your back against the pad and a slight bend in your elbows.',
      'Bring the handles together in front of your chest and squeeze for a second.',
      'Let them open slowly until you feel a stretch.',
    ],
    avoid: [
      'Letting your shoulders round forward.',
      'Letting the weight stack slam between reps.',
    ],
  ),
  GuideEntry(
    'Machine Chest Press',
    aliases: ['Chest Press', 'Chest Press Machine', 'Seated Chest Press'],
    steps: [
      'Set the seat so the handles line up with the middle of your chest.',
      'Sit with your back flat against the pad and your feet planted.',
      'Press the handles forward until your arms are straight, without locking hard.',
      'Return slowly until you feel a stretch in your chest.',
    ],
    avoid: [
      'Shrugging your shoulders up.',
      'Letting the plates touch between reps.',
    ],
  ),
  GuideEntry(
    'Push-ups',
    aliases: ['Push-up', 'Pushups', 'Press-ups', 'Press-up'],
    steps: [
      'Place your hands slightly wider than your shoulders and step back into a straight plank.',
      'Brace your abs and glutes so your body stays in one line from head to heels.',
      'Lower your chest to just above the floor, elbows about 45° from your body.',
      'Push the floor away until your arms are straight.',
    ],
    avoid: [
      'Sagging hips or a raised bum.',
      'Flaring your elbows straight out to the sides.',
      'Half reps: drop to your knees instead if you need to.',
    ],
  ),
  GuideEntry(
    'Diamond Push-ups',
    aliases: ['Diamond Pushups', 'Close Grip Push-ups', 'Triangle Push-ups'],
    steps: [
      'Make a diamond shape with your thumbs and index fingers under your chest.',
      'Step back into a straight plank.',
      'Lower your chest to your hands, keeping your elbows close to your body.',
      'Push back up until your arms are straight.',
    ],
    avoid: ['Sagging hips.', 'Letting your elbows flare out.'],
  ),
  GuideEntry(
    'Dips',
    aliases: ['Chest Dips', 'Parallel Bar Dips', 'Bar Dips', 'Weighted Dips'],
    steps: [
      'Grip the parallel bars, jump up and straighten your arms with your shoulders down.',
      'Lean slightly forward and lower yourself by bending your elbows.',
      'Go down until your upper arms are about parallel to the floor.',
      'Press back up until your arms are straight.',
    ],
    avoid: [
      'Going deeper than your shoulders are comfortable with.',
      'Shrugging your shoulders up to your ears.',
      'Swinging your legs for momentum.',
    ],
  ),
  GuideEntry(
    'Tricep Dips',
    aliases: ['Triceps Dips', 'Bench Dips', 'Chair Dips'],
    steps: [
      'Sit on the edge of a bench or sturdy chair with your hands next to your hips, fingers forward.',
      'Slide your hips off the edge with your legs out in front of you.',
      'Bend your elbows straight back to lower your hips until your elbows reach about 90°.',
      'Push through your palms to straighten your arms.',
    ],
    avoid: [
      'Letting your elbows flare out.',
      'Dipping so low it pinches the front of your shoulders.',
      'Letting your hips drift away from the bench.',
    ],
  ),

  // ── Shoulders ──────────────────────────────────────────────────────────
  GuideEntry(
    'Overhead Press',
    aliases: [
      'OHP',
      'Military Press',
      'Barbell Overhead Press',
      'Standing Overhead Press',
      'Barbell Shoulder Press',
      'Strict Press',
    ],
    steps: [
      'Hold the bar on your upper chest, hands just outside shoulder width, elbows slightly in front of the bar.',
      'Stand with your feet hip-width apart and squeeze your glutes and abs.',
      'Press the bar straight up, moving your head back slightly so the bar passes your chin.',
      'Finish with the bar over the middle of your feet and your head through your arms, then lower under control.',
    ],
    avoid: [
      'Leaning back so it turns into an incline press.',
      'Pushing the bar forward around your face instead of straight up.',
      'Bending your knees to drive the bar up (that is a push press).',
    ],
  ),
  GuideEntry(
    'Dumbbell Shoulder Press',
    aliases: [
      'DB Shoulder Press',
      'Shoulder Press',
      'Seated Dumbbell Press',
      'Seated Dumbbell Shoulder Press',
      'Seated DB Press',
      'Seated Shoulder Press',
      'Dumbbell Overhead Press',
    ],
    steps: [
      'Sit on an upright bench with back support, dumbbells at shoulder height, palms facing forward.',
      'Brace your abs and keep your back against the pad.',
      'Press the dumbbells up until your arms are straight, bringing them slightly together.',
      'Lower them slowly back to shoulder height.',
    ],
    avoid: [
      'Arching your lower back off the pad.',
      'Lowering only halfway.',
      'Banging the dumbbells together overhead.',
    ],
  ),
  GuideEntry(
    'Arnold Press',
    aliases: ['Arnold Dumbbell Press', 'Arnold Shoulder Press'],
    steps: [
      'Sit tall holding the dumbbells in front of your shoulders, palms facing you.',
      'As you press up, rotate your palms so they face forward at the top.',
      'Straighten your arms overhead without locking hard.',
      'Reverse the rotation on the way down, finishing with your palms facing you.',
    ],
    avoid: [
      'Rushing the rotation.',
      'Arching your lower back.',
      'Going heavier than you can rotate smoothly.',
    ],
  ),
  GuideEntry(
    'Lateral Raises',
    aliases: [
      'Lateral Raise',
      'Side Raises',
      'Side Lateral Raise',
      'Dumbbell Lateral Raise',
      'DB Lateral Raise',
    ],
    steps: [
      'Stand tall holding dumbbells at your sides with a slight bend in your elbows.',
      'Lean forward just a little and raise your arms out to the sides.',
      'Stop when your hands reach shoulder height, leading with your elbows.',
      'Lower slowly, taking about two seconds.',
    ],
    avoid: [
      'Swinging the weights up with your hips.',
      'Shrugging your shoulders toward your ears.',
      'Raising your arms above shoulder height.',
    ],
  ),
  GuideEntry(
    'Front Raises',
    aliases: ['Front Raise', 'Dumbbell Front Raise', 'Plate Front Raise'],
    steps: [
      'Stand tall holding dumbbells in front of your thighs, palms facing you.',
      'Keep a slight bend in your elbows and brace your abs.',
      'Raise the weights straight in front of you to shoulder height.',
      'Lower them slowly to your thighs.',
    ],
    avoid: [
      'Leaning back to swing the weight up.',
      'Going above shoulder height.',
      'Dropping the weight on the way down.',
    ],
  ),
  GuideEntry(
    'Face Pulls',
    aliases: ['Face Pull', 'Cable Face Pull', 'Rope Face Pull'],
    steps: [
      'Set a rope on a cable at face height and hold it with your thumbs pointing back toward you.',
      'Step back until your arms are straight and stand tall.',
      'Pull the rope toward your face, splitting the ends and driving your elbows high and back.',
      'Pause with your hands beside your ears, then return slowly.',
    ],
    avoid: [
      'Leaning back to use your bodyweight.',
      'Pulling to your chest with low elbows.',
      'Going heavy: this is a light, controlled movement.',
    ],
  ),
  GuideEntry(
    'Rear Delt Fly',
    aliases: [
      'Reverse Fly',
      'Reverse Flye',
      'Rear Delt Raise',
      'Rear Delt Flye',
      'Bent Over Reverse Fly',
      'Reverse Pec Deck',
    ],
    steps: [
      'Hinge forward at the hips with a flat back, dumbbells hanging under your chest.',
      'Keep a slight, fixed bend in your elbows.',
      'Raise your arms out to the sides until they are in line with your body.',
      'Lower slowly without letting the weights swing.',
    ],
    avoid: [
      'Swinging your torso up to lift the weight.',
      'Squeezing your shoulder blades hard, which shifts the work to your upper back.',
      'Weights so heavy your elbows bend more as you lift.',
    ],
  ),
  GuideEntry(
    'Shrugs',
    aliases: ['Shrug', 'Barbell Shrugs', 'Dumbbell Shrugs', 'DB Shrugs'],
    steps: [
      'Stand tall holding the weights at your sides or in front of your thighs.',
      'Keep your arms straight and relaxed.',
      'Lift your shoulders straight up toward your ears as high as you can.',
      'Hold for a second, then lower slowly.',
    ],
    avoid: [
      'Rolling your shoulders in circles.',
      'Bending your elbows to pull.',
      'Bouncing a heavy weight through short reps.',
    ],
  ),
  GuideEntry(
    'Upright Row',
    aliases: ['Upright Rows', 'Barbell Upright Row', 'Cable Upright Row'],
    steps: [
      'Hold a bar or dumbbells in front of your thighs, hands about shoulder-width apart.',
      'Lead with your elbows to pull the weight up close to your body.',
      'Stop when your elbows reach shoulder height.',
      'Lower slowly until your arms are straight.',
    ],
    avoid: [
      'A narrow grip, which can pinch your shoulders.',
      'Pulling higher than shoulder height.',
      'Swinging with your hips.',
    ],
  ),
  GuideEntry(
    'Pike Push-ups',
    aliases: ['Pike Pushups', 'Pike Push-up', 'Pike Press'],
    steps: [
      'Start in a push-up position, then walk your feet in and lift your hips into an upside-down V.',
      'Keep your hands shoulder-width apart and your head between your arms.',
      'Bend your elbows to lower the top of your head toward the floor just in front of your hands.',
      'Press back up until your arms are straight.',
    ],
    avoid: [
      'Letting your hips drop out of the V.',
      'Flaring your elbows straight out.',
      'Rushing the reps as you tire.',
    ],
  ),

  // ── Back ───────────────────────────────────────────────────────────────
  GuideEntry(
    'Deadlift',
    aliases: ['Conventional Deadlift', 'Barbell Deadlift'],
    steps: [
      'Stand with your feet hip-width apart and the bar over the middle of your feet.',
      'Hinge down and grip the bar just outside your legs, then bend your knees until your shins touch it.',
      'Lift your chest to flatten your back and pull the slack out of the bar.',
      'Push the floor away, keeping the bar against your legs, and stand tall with your hips and knees straight.',
      'Lower it by pushing your hips back, then bending your knees once the bar passes them.',
    ],
    avoid: [
      'Rounding your lower back.',
      'Letting the bar drift away from your legs.',
      'Leaning back or shrugging at the top.',
    ],
  ),
  GuideEntry(
    'Sumo Deadlift',
    aliases: ['Sumo Deadlifts', 'Barbell Sumo Deadlift'],
    steps: [
      'Stand with a wide stance, toes turned out, and the bar over the middle of your feet.',
      'Grip the bar inside your knees with your arms hanging straight down.',
      'Push your knees out, lift your chest and flatten your back.',
      'Push the floor away and stand tall with your hips through, then lower under control.',
    ],
    avoid: [
      'Your hips shooting up before the bar moves.',
      'Knees caving in.',
      'Rounding your back.',
    ],
  ),
  GuideEntry(
    'Trap Bar Deadlift',
    aliases: ['Hex Bar Deadlift', 'Trap Bar Deadlifts'],
    steps: [
      'Stand in the middle of the trap bar with your feet hip-width apart.',
      'Hinge and bend your knees to grip the handles, chest up and back flat.',
      'Push the floor away and stand tall.',
      'Lower under control by pushing your hips back and bending your knees.',
    ],
    avoid: ['Rounding your back.', 'Your hips rising before your chest.'],
  ),
  GuideEntry(
    'Romanian Deadlift',
    aliases: [
      'RDL',
      'Romanian Deadlifts',
      'Barbell Romanian Deadlift',
      'Dumbbell Romanian Deadlift',
      'DB RDL',
      'Dumbbell RDL',
    ],
    steps: [
      'Stand holding the bar at your thighs, hands just outside your legs.',
      'Unlock your knees slightly and keep them there.',
      'Push your hips back and slide the bar down your thighs with a flat back.',
      'Stop when you feel a strong stretch in your hamstrings, usually just below the knees.',
      'Drive your hips forward to stand back up, squeezing your glutes.',
    ],
    avoid: [
      'Rounding your back to reach lower.',
      'Bending your knees more and more until it becomes a squat.',
      'Letting the bar drift away from your legs.',
    ],
  ),
  GuideEntry(
    'Good Morning',
    aliases: ['Good Mornings', 'Barbell Good Morning'],
    steps: [
      'Rest a bar on your upper back as you would for a squat.',
      'Unlock your knees and push your hips back, lowering your chest with a flat back.',
      'Stop when you feel a strong hamstring stretch, around parallel or higher.',
      'Drive your hips forward to stand up.',
    ],
    avoid: [
      'Rounding your back.',
      'Going heavy before the hinge feels natural.',
    ],
  ),
  GuideEntry(
    'Barbell Row',
    aliases: [
      'Bent Over Row',
      'Bent-Over Barbell Row',
      'Barbell Bent Over Row',
      'BB Row',
    ],
    steps: [
      'Hold the bar with an overhand grip slightly wider than shoulder width.',
      'Hinge forward until your torso is at about 45° or lower, knees slightly bent, back flat.',
      'Pull the bar to your lower ribs, driving your elbows back.',
      'Lower it under control until your arms are straight.',
    ],
    avoid: [
      'Standing up a little more with every rep.',
      'Jerking the bar up with your hips.',
      'Rounding your lower back.',
    ],
  ),
  GuideEntry(
    'Pendlay Row',
    aliases: ['Pendlay Rows'],
    steps: [
      'Set up with the bar on the floor over the middle of your feet and your torso nearly parallel to the floor.',
      'Grip slightly wider than shoulder width with a flat back.',
      'Pull the bar explosively to your lower chest without lifting your torso.',
      'Return the bar to the floor and reset before each rep.',
    ],
    avoid: [
      'Raising your chest to help move the bar.',
      'Bouncing the bar between reps.',
      'Rounding your back.',
    ],
  ),
  GuideEntry(
    'T-Bar Row',
    aliases: ['T Bar Row', 'Landmine Row'],
    steps: [
      'Straddle the bar, hinge to about 45° with a flat back and grip the handle.',
      'Pull the weight toward your chest, driving your elbows back.',
      'Lower it slowly until your arms are straight.',
    ],
    avoid: [
      'Standing more upright with each rep.',
      'Rounding your back.',
      'Jerking the weight with your hips.',
    ],
  ),
  GuideEntry(
    'One-Arm DB Row',
    aliases: [
      'One-Arm Dumbbell Row',
      'Single-Arm Dumbbell Row',
      'Single Arm DB Row',
      'Dumbbell Row',
      'DB Row',
      'One Arm Row',
    ],
    steps: [
      'Put one knee and the same-side hand on a bench, other foot on the floor.',
      'Hold a dumbbell in your free hand with your back flat and arm straight.',
      'Row the dumbbell toward your hip, driving your elbow back.',
      'Lower it slowly until your arm is straight and you feel a stretch. Finish the set, then switch sides.',
    ],
    avoid: [
      'Twisting your torso to lift the weight.',
      'Pulling to your chest instead of your hip.',
      'Rounding your back.',
    ],
  ),
  GuideEntry(
    'Incline DB Row',
    aliases: ['Incline Dumbbell Row', 'Chest Supported Dumbbell Row'],
    steps: [
      'Set a bench to about 30–45° and lie chest down, dumbbells hanging below you.',
      'Keep your chest on the pad and your neck in line with your back.',
      'Row the dumbbells up until your elbows pass your torso.',
      'Lower them slowly to a full stretch.',
    ],
    avoid: [
      'Lifting your chest off the pad.',
      'Shrugging instead of rowing.',
      'Cutting the stretch short.',
    ],
  ),
  GuideEntry(
    'Chest-Supported Row',
    aliases: ['Chest Supported Row', 'Machine Row', 'Seal Row'],
    steps: [
      'Set the chest pad so you can just reach the handles with straight arms.',
      'Press your chest into the pad and keep it there.',
      'Pull the handles toward your ribs, driving your elbows back.',
      'Return slowly until your arms are straight.',
    ],
    avoid: [
      'Coming off the pad to heave the weight.',
      'Shrugging your shoulders up.',
      'Short, choppy reps.',
    ],
  ),
  GuideEntry(
    'Seated Cable Row',
    aliases: ['Cable Row', 'Seated Row', 'Low Cable Row'],
    steps: [
      'Sit with your feet on the platform, knees slightly bent, holding the handle with straight arms.',
      'Sit tall with your chest up.',
      'Pull the handle to your stomach, driving your elbows back and squeezing your shoulder blades.',
      'Let your arms straighten slowly, reaching forward a little for a stretch.',
    ],
    avoid: [
      'Rocking back and forth to move the weight.',
      'Rounding your back in the stretch.',
      'Shrugging toward your ears.',
    ],
  ),
  GuideEntry(
    'Lat Pulldown',
    aliases: [
      'Lat Pull Down',
      'Lat Pulldowns',
      'Wide Grip Lat Pulldown',
      'Pulldown',
      'Cable Pulldown',
    ],
    steps: [
      'Set the knee pad so your thighs are locked in, and grip the bar slightly wider than your shoulders.',
      'Sit tall and lean back slightly.',
      'Pull the bar to your upper chest, driving your elbows down toward your sides.',
      'Let the bar rise slowly until your arms are straight.',
    ],
    avoid: [
      'Pulling the bar behind your neck.',
      'Leaning far back to use momentum.',
      'Letting the weight yank your arms up.',
    ],
  ),
  GuideEntry(
    'Pull-ups',
    aliases: ['Pull-up', 'Pullups', 'Wide Grip Pull-ups'],
    steps: [
      'Hang from the bar with your hands slightly wider than your shoulders, palms facing away.',
      'Pull your shoulders down and brace your abs.',
      'Pull until your chin is over the bar, driving your elbows down.',
      'Lower yourself all the way to straight arms under control.',
    ],
    avoid: [
      'Kipping or swinging.',
      'Half reps that stop short at the bottom.',
      'Craning your neck to get your chin over.',
    ],
  ),
  GuideEntry(
    'Weighted Pull-ups',
    aliases: ['Weighted Pull-up', 'Weighted Pullups'],
    steps: [
      'Add weight with a dip belt, or hold a dumbbell between your feet.',
      'Hang with your hands slightly wider than your shoulders, palms facing away, and brace.',
      'Pull until your chin clears the bar.',
      'Lower slowly to a full hang.',
    ],
    avoid: [
      'Adding weight before you can do clean bodyweight reps.',
      'Swinging.',
      'Shortening the range as the weight goes up.',
    ],
  ),
  GuideEntry(
    'Chin-ups',
    aliases: ['Chin-up', 'Chinups'],
    steps: [
      'Hang from the bar with your hands shoulder-width apart, palms facing you.',
      'Pull your shoulders down and brace your abs.',
      'Pull until your chin clears the bar.',
      'Lower yourself to straight arms under control.',
    ],
    avoid: [
      'Swinging.',
      'Half reps.',
      'Letting your shoulders shrug up at the bottom.',
    ],
  ),
  GuideEntry(
    'Inverted Row',
    aliases: [
      'Inverted Rows',
      'Bodyweight Row',
      'Australian Pull-up',
      'Ring Row',
    ],
    steps: [
      'Set a bar at about waist height and hang under it with straight arms, heels on the floor.',
      'Keep your body straight from head to heels.',
      'Pull your chest to the bar, squeezing your shoulder blades.',
      'Lower slowly until your arms are straight.',
    ],
    avoid: [
      'Letting your hips sag.',
      'Leading with your chin.',
      'Walking your feet in mid-set to make it easier.',
    ],
  ),
  GuideEntry(
    'Power Clean',
    aliases: ['Power Cleans', 'Barbell Power Clean', 'Clean'],
    steps: [
      'Set up like a deadlift: bar over the middle of your feet, hands just outside your legs, back flat.',
      'Lift the bar smoothly to above your knees, keeping it close.',
      'Jump: drive hard through your legs and hips, shrug, and pull yourself under the bar.',
      'Catch the bar on the front of your shoulders with your elbows high in a quarter squat, then stand.',
    ],
    avoid: [
      'Pulling early with your arms.',
      'Letting the bar swing away from your body.',
      'Going heavy before the technique is smooth: practise with light weight first.',
    ],
  ),

  // ── Arms ───────────────────────────────────────────────────────────────
  GuideEntry(
    'Barbell Curl',
    aliases: ['BB Curl', 'Standing Barbell Curl', 'EZ Bar Curl'],
    steps: [
      'Stand holding the bar at shoulder width, palms forward, arms straight.',
      'Pin your elbows to your sides.',
      'Curl the bar up toward your shoulders, squeezing your biceps.',
      'Lower it slowly until your arms are straight.',
    ],
    avoid: [
      'Swinging your back to lift the bar.',
      'Letting your elbows drift forward.',
      'Dropping the weight on the way down.',
    ],
  ),
  GuideEntry(
    'Dumbbell Curl',
    aliases: [
      'Bicep Curl',
      'Dumbbell Bicep Curl',
      'DB Curl',
      'Alternating Dumbbell Curl',
      'Standing Dumbbell Curl',
    ],
    steps: [
      'Stand holding dumbbells at your sides, palms facing forward.',
      'Keep your elbows by your sides.',
      'Curl the dumbbells up toward your shoulders.',
      'Lower them slowly until your arms are straight.',
    ],
    avoid: [
      'Swinging the weights up.',
      'Letting your elbows move forward.',
      'Half reps.',
    ],
  ),
  GuideEntry(
    'Hammer Curl',
    aliases: ['Dumbbell Hammer Curl', 'DB Hammer Curl', 'Rope Hammer Curl'],
    steps: [
      'Stand holding dumbbells at your sides, palms facing your body.',
      'Keep your elbows pinned to your sides and your palms facing in throughout.',
      'Curl the dumbbells toward your shoulders.',
      'Lower them slowly until your arms are straight.',
    ],
    avoid: [
      'Swinging the weights.',
      'Rotating your wrists.',
      'Letting your elbows drift forward.',
    ],
  ),
  GuideEntry(
    'Cable Curl',
    aliases: ['Cable Bicep Curl', 'Cable Biceps Curl'],
    steps: [
      'Attach a straight or EZ bar to a low pulley and stand close to it, palms up.',
      'Pin your elbows to your sides.',
      'Curl the bar toward your shoulders and squeeze.',
      'Lower slowly until your arms are straight.',
    ],
    avoid: [
      'Leaning back.',
      'Letting your elbows drift forward.',
      'Letting the stack pull your arms down fast.',
    ],
  ),
  GuideEntry(
    'Incline DB Curl',
    aliases: ['Incline Dumbbell Curl', 'Incline Curl'],
    steps: [
      'Set a bench to about 45–60° and sit back with the dumbbells hanging straight down.',
      'Keep your shoulders back against the bench, palms facing forward.',
      'Curl the dumbbells up without moving your upper arms.',
      'Lower them all the way to a full stretch.',
    ],
    avoid: [
      'Lifting your shoulders off the bench.',
      'Swinging your elbows forward.',
      'Cutting the stretch short.',
    ],
  ),
  GuideEntry(
    'Preacher Curl',
    aliases: [
      'EZ Bar Preacher Curl',
      'Dumbbell Preacher Curl',
      'Machine Preacher Curl',
    ],
    steps: [
      'Sit at the preacher bench with your armpits snug against the top of the pad.',
      'Hold the bar with your palms up and the backs of your arms on the pad.',
      'Curl the bar up until your forearms are almost vertical.',
      'Lower slowly until your arms are nearly straight.',
    ],
    avoid: [
      'Dropping fast into the bottom, which is hard on your elbows.',
      'Lifting your elbows off the pad.',
      'Locking out hard at the bottom with a heavy weight.',
    ],
  ),
  GuideEntry(
    'Concentration Curl',
    aliases: ['Concentration Curls', 'Seated Concentration Curl'],
    steps: [
      'Sit on a bench, lean forward and brace the back of your upper arm against your inner thigh.',
      'Hold a dumbbell with your arm straight, palm up.',
      'Curl it toward your shoulder and squeeze.',
      'Lower it slowly until your arm is straight, then switch arms after the set.',
    ],
    avoid: ['Using your shoulder to lift the weight.', 'Rushing the reps.'],
  ),
  GuideEntry(
    'Tricep Pushdown',
    aliases: [
      'Cable Pushdown',
      'Rope Pushdown',
      'Tricep Rope Pushdown',
      'Cable Tricep Pushdown',
      'Tricep Pressdown',
    ],
    steps: [
      'Attach a rope or bar to a high pulley and grip it with your elbows at your sides.',
      'Stand tall with a slight forward lean.',
      'Push down until your arms are fully straight, squeezing your triceps.',
      'Let your forearms come back up to about 90° without moving your elbows.',
    ],
    avoid: [
      'Letting your elbows drift forward and back.',
      'Leaning over the weight to push with your body.',
      'Letting the stack yank your hands up.',
    ],
  ),
  GuideEntry(
    'Overhead Tricep Extension',
    aliases: [
      'Dumbbell Overhead Extension',
      'Overhead Dumbbell Extension',
      'Cable Overhead Extension',
      'Overhead Cable Extension',
      'Overhead Extension',
      'Tricep Extension',
    ],
    steps: [
      'Hold one dumbbell overhead with both hands, or a rope from a low pulley while facing away.',
      'Keep your elbows pointing forward and close to your head.',
      'Lower the weight behind your head until you feel a deep stretch.',
      'Straighten your arms back overhead.',
    ],
    avoid: [
      'Letting your elbows flare out wide.',
      'Arching your lower back.',
      'Cutting the stretch short.',
    ],
  ),
  GuideEntry(
    'Skull Crushers',
    aliases: [
      'Skull Crusher',
      'Lying Tricep Extension',
      'EZ Bar Skull Crusher',
      'Dumbbell Skull Crusher',
    ],
    steps: [
      'Lie on a bench holding an EZ bar or dumbbells over your chest with straight arms.',
      'Tilt your arms slightly back toward your head.',
      'Bend only at the elbows to lower the weight toward your forehead or just behind your head.',
      'Straighten your arms again without moving your upper arms.',
    ],
    avoid: [
      'Letting your elbows flare out.',
      'Moving your upper arms, which turns it into a pullover.',
      'Going heavy before the movement feels smooth.',
    ],
  ),
  GuideEntry(
    'Tricep Kickback',
    aliases: ['Dumbbell Kickback', 'Tricep Kickbacks', 'DB Kickback'],
    steps: [
      'Hinge forward with a flat back and pin your upper arm to your side, parallel to the floor.',
      'Straighten your arm back until it is in line with your body and squeeze.',
      'Lower slowly until your elbow is at 90°.',
    ],
    avoid: ['Swinging the weight.', 'Letting your upper arm drop.'],
  ),

  // ── Legs ───────────────────────────────────────────────────────────────
  GuideEntry(
    'Squat',
    aliases: [
      'Back Squat',
      'Barbell Squat',
      'Barbell Back Squat',
      'High Bar Squat',
      'Low Bar Squat',
    ],
    steps: [
      'Rest the bar on your upper back, not your neck, and step out with your feet about shoulder-width apart, toes slightly out.',
      'Take a big breath and brace your abs.',
      'Sit down between your heels, pushing your knees out in line with your toes.',
      'Go down until your hip crease is at or below your knees, if your mobility allows.',
      'Drive back up through your whole foot, keeping your chest up.',
    ],
    avoid: [
      'Knees caving in.',
      'Heels lifting off the floor.',
      'Squatting heavy without safety pins or a spotter.',
    ],
  ),
  GuideEntry(
    'Front Squat',
    aliases: ['Barbell Front Squat'],
    steps: [
      'Rest the bar on the front of your shoulders, close to your throat, with your elbows high.',
      'Stand with your feet about shoulder-width apart, toes slightly out, and brace.',
      'Squat down keeping your torso upright and your elbows up.',
      'Drive back up through your whole foot.',
    ],
    avoid: [
      'Dropping your elbows, which lets the bar roll forward.',
      'Rounding your upper back.',
      'Rising hips-first.',
    ],
  ),
  GuideEntry(
    'Goblet Squat',
    aliases: ['Dumbbell Goblet Squat', 'Kettlebell Goblet Squat'],
    steps: [
      'Hold a dumbbell or kettlebell against your chest with both hands.',
      'Stand with your feet shoulder-width apart, toes slightly out.',
      'Squat down between your knees, elbows inside your knees, chest up.',
      'Stand back up through your whole foot.',
    ],
    avoid: ['Rounding your back.', 'Heels lifting.', 'Knees caving in.'],
  ),
  GuideEntry(
    'Hack Squat',
    aliases: ['Machine Hack Squat'],
    steps: [
      'Stand on the platform with your back and shoulders against the pads, feet shoulder-width apart.',
      'Release the safety handles and brace.',
      'Lower until your thighs are at least parallel to the platform.',
      'Press back up without locking your knees hard.',
    ],
    avoid: ['Heels lifting.', 'Knees caving in.', 'Bouncing at the bottom.'],
  ),
  GuideEntry(
    'Leg Press',
    aliases: ['Machine Leg Press', '45 Degree Leg Press'],
    steps: [
      'Sit with your back flat against the pad and your feet shoulder-width apart in the middle of the platform.',
      'Release the safeties and lower the platform toward your chest.',
      'Stop before your lower back starts to lift off the pad.',
      'Press back up through your whole foot without locking your knees.',
    ],
    avoid: [
      'Your lower back peeling off the seat at the bottom.',
      'Locking your knees out hard.',
      'Knees caving in.',
    ],
  ),
  GuideEntry(
    'Bulgarian Split Squat',
    aliases: ['Rear Foot Elevated Split Squat', 'BSS', 'Split Squat'],
    steps: [
      'Stand about a stride in front of a bench and rest the top of your back foot on it.',
      'Hold dumbbells at your sides or keep your hands on your hips.',
      'Lower straight down until your back knee nearly touches the floor.',
      'Push through your front foot to stand back up. Do all your reps, then switch legs.',
    ],
    avoid: [
      'Standing too close to the bench.',
      'Letting your front knee cave in.',
      'Pushing off with your back foot.',
    ],
  ),
  GuideEntry(
    'Lunges',
    aliases: [
      'Lunge',
      'Walking Lunges',
      'Dumbbell Lunges',
      'Reverse Lunges',
      'Forward Lunges',
    ],
    steps: [
      'Stand tall, then take a long step forward (or back, for reverse lunges).',
      'Lower until both knees are bent about 90° and your back knee is just above the floor.',
      'Push through your front foot to return, or to step through when walking.',
      'Alternate legs.',
    ],
    avoid: [
      'Letting your front knee cave in.',
      'Short steps that push your front knee far past your toes.',
      'Leaning your torso forward.',
    ],
  ),
  GuideEntry(
    'Step-ups',
    aliases: ['Step-up', 'Dumbbell Step-ups', 'Box Step-ups'],
    steps: [
      'Stand facing a box or bench about knee height.',
      'Plant one whole foot on top.',
      'Push through that foot to stand up on the box, without pushing off your back leg.',
      'Step down slowly and repeat.',
    ],
    avoid: [
      'Pushing off the floor with your back foot.',
      'A box so high your hips tuck under.',
    ],
  ),
  GuideEntry(
    'Leg Extension',
    aliases: ['Machine Leg Extension', 'Seated Leg Extension'],
    steps: [
      'Sit with the pad on your lower shins, just above your ankles, and your knees lined up with the machine’s pivot.',
      'Hold the handles and sit tall.',
      'Straighten your legs fully and squeeze your quads.',
      'Lower slowly.',
    ],
    avoid: [
      'Kicking the weight up.',
      'Lifting your hips off the seat.',
      'Letting the stack drop.',
    ],
  ),
  GuideEntry(
    'Leg Curl',
    aliases: [
      'Seated Leg Curl',
      'Hamstring Curl',
      'Machine Leg Curl',
      'Seated Hamstring Curl',
    ],
    steps: [
      'Sit with the pad just above your heels and the thigh pad locking your legs in.',
      'Line your knees up with the machine’s pivot.',
      'Curl your heels down and back as far as you can.',
      'Return slowly until your legs are nearly straight.',
    ],
    avoid: [
      'Lifting your hips.',
      'Swinging the weight.',
      'Cutting the range short.',
    ],
  ),
  GuideEntry(
    'Lying Leg Curl',
    aliases: ['Prone Leg Curl', 'Lying Hamstring Curl'],
    steps: [
      'Lie face down with the pad just above your heels and your knees just off the edge of the bench.',
      'Hold the handles and press your hips into the bench.',
      'Curl your heels toward your glutes.',
      'Lower slowly until your legs are nearly straight.',
    ],
    avoid: [
      'Your hips lifting off the bench.',
      'Swinging.',
      'Dropping the weight.',
    ],
  ),
  GuideEntry(
    'Nordic Curl',
    aliases: ['Nordic Hamstring Curl', 'Nordics'],
    steps: [
      'Kneel with your heels anchored under something solid or held by a partner.',
      'Keep a straight line from your knees to your head.',
      'Lower your body forward as slowly as you can, catching yourself with your hands.',
      'Push off lightly with your hands and pull yourself back up with your hamstrings.',
    ],
    avoid: ['Bending at the hips.', 'Dropping fast.'],
  ),
  GuideEntry(
    'Hip Thrust',
    aliases: ['Barbell Hip Thrust', 'Glute Thrust'],
    steps: [
      'Sit with your upper back against a bench and a padded bar across your hips.',
      'Plant your feet hip-width apart so your shins are vertical at the top.',
      'Drive through your heels to lift your hips until your body is flat from shoulders to knees.',
      'Squeeze your glutes for a second, then lower.',
    ],
    avoid: [
      'Arching your lower back at the top.',
      'Pushing through your toes.',
      'Rushing the squeeze at the top.',
    ],
  ),
  GuideEntry(
    'Glute Bridge',
    aliases: ['Hip Bridge', 'Bridge'],
    steps: [
      'Lie on your back with your knees bent and your feet flat, hip-width apart.',
      'Press through your heels to lift your hips until your body is straight from shoulders to knees.',
      'Squeeze your glutes at the top, then lower slowly.',
    ],
    avoid: ['Arching your lower back.', 'Pushing through your toes.'],
  ),
  GuideEntry(
    'Hip Abduction',
    aliases: ['Abductor Machine', 'Seated Hip Abduction', 'Machine Abduction'],
    steps: [
      'Sit in the machine with the pads on the outside of your knees.',
      'Push your knees out as wide as you can and pause.',
      'Return slowly.',
    ],
    avoid: ['Letting the weight slam.', 'Rocking forward and back.'],
  ),
  GuideEntry(
    'Hip Adduction',
    aliases: ['Adductor Machine', 'Seated Hip Adduction', 'Machine Adduction'],
    steps: [
      'Sit in the machine with the pads on the inside of your knees, legs open.',
      'Squeeze your knees together and pause.',
      'Open slowly back to the stretch.',
    ],
    avoid: [
      'Starting wider than feels comfortable.',
      'Letting the weight snap back.',
    ],
  ),
  GuideEntry(
    'Calf Raises',
    aliases: [
      'Standing Calf Raise',
      'Machine Calf Raise',
      'Smith Machine Calf Raise',
      'Dumbbell Calf Raise',
    ],
    steps: [
      'Stand with the balls of your feet on a step or platform, heels hanging off.',
      'Lower your heels as far as you can for a deep stretch.',
      'Rise up onto your toes as high as you can and pause.',
      'Lower slowly back into the stretch.',
    ],
    avoid: [
      'Bouncing at the bottom.',
      'Bending your knees to help.',
      'Short, fast reps.',
    ],
  ),
  GuideEntry(
    'Seated Calf Raise',
    aliases: ['Seated Calf Raises'],
    steps: [
      'Sit with the balls of your feet on the platform and the pad on your lower thighs.',
      'Lower your heels for a full stretch.',
      'Push up onto your toes as high as you can and pause.',
    ],
    avoid: ['Bouncing at the bottom.', 'Half reps.'],
  ),
  GuideEntry(
    'Wall Sit',
    aliases: ['Wall Squat', 'Wall Sits'],
    steps: [
      'Lean your back against a wall and slide down until your knees are at 90°.',
      'Keep your feet flat and your knees over your ankles.',
      'Hold for the time.',
    ],
    avoid: [
      'Pushing on your thighs with your hands.',
      'Letting your knees drift past your toes.',
    ],
  ),
  GuideEntry(
    'Kettlebell Swing',
    aliases: ['KB Swing', 'Russian Kettlebell Swing'],
    steps: [
      'Stand with your feet a bit wider than your shoulders, kettlebell a foot in front of you.',
      'Hinge and hike the bell back between your legs.',
      'Snap your hips forward to swing it to chest height, arms relaxed.',
      'Let it fall back between your legs and hinge straight into the next rep.',
    ],
    avoid: [
      'Squatting instead of hinging.',
      'Lifting the bell with your arms.',
      'Rounding your back.',
    ],
  ),
  GuideEntry(
    "Farmer's Carry",
    aliases: ["Farmer's Walk", 'Farmer Carry', 'Loaded Carry'],
    steps: [
      'Pick up heavy dumbbells or kettlebells with a flat back.',
      'Stand tall, shoulders back and abs braced.',
      'Walk with short, quick steps for the distance or time.',
      'Set the weights down with a flat back.',
    ],
    avoid: ['Leaning to one side.', 'Shrugging your shoulders up.'],
  ),
  GuideEntry(
    'Thrusters',
    aliases: ['Thruster', 'Dumbbell Thruster', 'Barbell Thruster'],
    steps: [
      'Hold the weights at your shoulders.',
      'Squat down to at least parallel.',
      'Drive up hard and use that momentum to press the weights overhead.',
      'Lower them to your shoulders as you go into the next squat.',
    ],
    avoid: [
      'Pressing before your legs have finished driving.',
      'Rounding your back at the bottom.',
    ],
  ),

  // ── Core ───────────────────────────────────────────────────────────────
  GuideEntry(
    'Plank',
    aliases: ['Front Plank', 'Forearm Plank', 'Plank Hold'],
    steps: [
      'Rest on your forearms with your elbows under your shoulders and your legs straight behind you.',
      'Squeeze your glutes and brace your abs so your body forms one straight line.',
      'Breathe steadily and hold for the time.',
    ],
    avoid: [
      'Hips sagging or piking up.',
      'Holding your breath.',
      'Looking up: keep your neck in line with your back.',
    ],
  ),
  GuideEntry(
    'Side Plank',
    aliases: ['Side Planks', 'Forearm Side Plank'],
    steps: [
      'Lie on one side and prop yourself on your forearm, elbow under your shoulder.',
      'Lift your hips so your body is straight from head to feet.',
      'Hold for the time, then switch sides.',
    ],
    avoid: ['Letting your hips drop.', 'Rolling forward or back.'],
  ),
  GuideEntry(
    'Plank Shoulder Taps',
    aliases: ['Shoulder Taps', 'Plank Taps'],
    steps: [
      'Start in a high plank with your hands under your shoulders and your feet a bit wider than your hips.',
      'Lift one hand to tap the opposite shoulder.',
      'Put it back down and tap with the other hand, keeping your hips still.',
    ],
    avoid: ['Rocking your hips side to side.', 'Your hips piking up.'],
  ),
  GuideEntry(
    'Hollow Body Hold',
    aliases: ['Hollow Hold', 'Hollow Body'],
    steps: [
      'Lie on your back and press your lower back into the floor.',
      'Lift your shoulders and legs off the floor, arms reaching past your head.',
      'Hold that curved shape while breathing steadily.',
    ],
    avoid: [
      'Your lower back lifting off the floor: bend your knees or bring your arms forward to make it easier.',
      'Holding your breath.',
    ],
  ),
  GuideEntry(
    'V-ups',
    aliases: ['V-up', 'V Sit-ups', 'V-Sit Ups'],
    steps: [
      'Lie on your back with your arms past your head and your legs straight.',
      'Lift your arms and legs together so they meet over your hips, balancing on your bum.',
      'Lower both back down under control.',
    ],
    avoid: [
      'Flopping back down.',
      'Swinging up with momentum: bend your knees (tuck-ups) if you need an easier version.',
    ],
  ),
  GuideEntry(
    'Crunches',
    aliases: ['Crunch', 'Abdominal Crunch', 'Ab Crunch'],
    steps: [
      'Lie on your back with your knees bent and feet flat, hands by your ears or across your chest.',
      'Curl your shoulders off the floor by squeezing your abs.',
      'Pause, then lower slowly.',
    ],
    avoid: ['Pulling on your neck.', 'Sitting all the way up.'],
  ),
  GuideEntry(
    'Sit-ups',
    aliases: ['Sit-up', 'Situps'],
    steps: [
      'Lie on your back with your knees bent and feet flat, anchored if you need it.',
      'Curl up until your chest is close to your knees.',
      'Lower slowly back down.',
    ],
    avoid: [
      'Yanking yourself up with your arms or neck.',
      'Dropping back down.',
    ],
  ),
  GuideEntry(
    'Russian Twist',
    aliases: ['Russian Twists', 'Seated Twist'],
    steps: [
      'Sit with your knees bent and lean back to about 45° with a straight back.',
      'Hold your hands or a weight in front of your chest.',
      'Rotate your torso to bring your hands beside one hip, then the other.',
    ],
    avoid: ['Only moving your arms.', 'Rounding your back.'],
  ),
  GuideEntry(
    'Lying Leg Raise',
    aliases: ['Leg Raises', 'Leg Raise', 'Lying Leg Raises'],
    steps: [
      'Lie on your back with your legs straight and your hands under your hips or by your sides.',
      'Press your lower back into the floor.',
      'Raise your legs until they point at the ceiling.',
      'Lower them slowly, stopping before your lower back arches.',
    ],
    avoid: ['Your lower back arching off the floor.', 'Dropping your legs.'],
  ),
  GuideEntry(
    'Hanging Leg Raise',
    aliases: [
      'Hanging Leg Raises',
      'Hanging Knee Raise',
      'Hanging Knee Raises',
    ],
    steps: [
      'Hang from a bar with straight arms and your shoulders pulled down.',
      'Raise your legs, or your knees for an easier version, by curling your pelvis up.',
      'Lower slowly without swinging.',
    ],
    avoid: [
      'Swinging for momentum.',
      'Only lifting your legs to hip height without curling your pelvis.',
    ],
  ),
  GuideEntry(
    'Cable Crunch',
    aliases: ['Cable Crunches', 'Kneeling Cable Crunch'],
    steps: [
      'Kneel facing a high pulley, holding a rope beside your head.',
      'Keep your hips still and crunch down, bringing your elbows toward your thighs.',
      'Return slowly.',
    ],
    avoid: [
      'Pulling with your arms.',
      'Sitting back on your heels to move the weight.',
    ],
  ),
  GuideEntry(
    'Ab Wheel Rollout',
    aliases: ['Ab Rollout', 'Ab Wheel', 'Ab Wheel Rollouts'],
    steps: [
      'Kneel holding an ab wheel on the floor under your shoulders.',
      'Brace your abs and roll the wheel forward slowly, keeping your back flat.',
      'Go as far as you can without your hips sagging.',
      'Pull the wheel back toward your knees using your abs.',
    ],
    avoid: ['Your lower back arching.', 'Bending at the hips to roll back.'],
  ),
  GuideEntry(
    'Dead Bug',
    aliases: ['Dead Bugs'],
    steps: [
      'Lie on your back with your arms pointing up and your knees bent at 90° over your hips.',
      'Press your lower back into the floor.',
      'Slowly lower one arm and the opposite leg toward the floor.',
      'Bring them back and switch sides.',
    ],
    avoid: ['Your lower back lifting off the floor.', 'Rushing.'],
  ),
  GuideEntry(
    'Bird Dog',
    aliases: ['Bird Dogs'],
    steps: [
      'Start on all fours, hands under your shoulders and knees under your hips.',
      'Reach one arm forward and the opposite leg back until both are in line with your body.',
      'Pause, bring them back and switch sides.',
    ],
    avoid: ['Twisting your hips.', 'Arching your back.'],
  ),
  GuideEntry(
    'Mountain Climbers',
    aliases: ['Mountain Climber'],
    steps: [
      'Start in a high plank with your hands under your shoulders.',
      'Drive one knee toward your chest, then switch legs quickly, like running in place.',
      'Keep your hips level and your shoulders over your hands.',
    ],
    avoid: [
      'Your hips bouncing up.',
      'Your shoulders drifting behind your hands.',
    ],
  ),

  // ── Jumps and conditioning ─────────────────────────────────────────────
  GuideEntry(
    'Jump Squats',
    aliases: ['Jump Squat', 'Squat Jumps', 'Squat Jump'],
    steps: [
      'Stand with your feet shoulder-width apart.',
      'Squat down to about parallel and swing your arms back.',
      'Jump straight up as high as you can, swinging your arms up.',
      'Land softly through your whole foot and go straight into the next squat.',
    ],
    avoid: ['Landing stiff-legged.', 'Knees caving in on the landing.'],
  ),
  GuideEntry(
    'Jump Lunges',
    aliases: ['Jumping Lunges', 'Lunge Jumps', 'Split Jumps'],
    steps: [
      'Start in a lunge with both knees bent.',
      'Jump up explosively and switch legs in the air.',
      'Land softly in a lunge with the other leg forward and go straight into the next jump.',
    ],
    avoid: [
      'Landing stiff-legged.',
      'Your front knee caving in.',
      'Slamming your back knee into the floor.',
    ],
  ),
  GuideEntry(
    'Box Jumps',
    aliases: ['Box Jump'],
    steps: [
      'Stand facing a sturdy box with your feet hip-width apart.',
      'Dip into a quarter squat and swing your arms back.',
      'Jump onto the box and land softly with both feet flat, knees bent.',
      'Stand tall, then step down rather than jumping down.',
    ],
    avoid: [
      'A box too high to land on in control.',
      'Jumping back down.',
      'Landing on your toes or heels only.',
    ],
  ),
  GuideEntry(
    'Lateral Jumps',
    aliases: ['Lateral Jump', 'Side to Side Jumps', 'Lateral Hops'],
    steps: [
      'Stand with your feet together and your knees soft.',
      'Jump sideways over an imaginary line, landing on both feet.',
      'Jump straight back and keep going side to side.',
    ],
    avoid: ['Landing stiff-legged.', 'Knees caving in.'],
  ),
  GuideEntry(
    'Skaters',
    aliases: ['Skater Jumps', 'Speed Skaters', 'Skater Hops'],
    steps: [
      'Stand on one leg with your knee slightly bent.',
      'Leap sideways onto the other foot and land softly.',
      'Swing your trailing leg behind you and reach across with the opposite arm.',
      'Bound back to the other side.',
    ],
    avoid: ['Landing on a straight knee.', 'Your knee caving in as you land.'],
  ),
  GuideEntry(
    'Burpees',
    aliases: ['Burpee'],
    steps: [
      'From standing, squat down and put your hands on the floor.',
      'Jump or step your feet back into a plank, adding a push-up if you like.',
      'Jump or step your feet back to your hands.',
      'Jump up with your arms overhead.',
    ],
    avoid: [
      'Sagging hips in the plank.',
      'Landing heavily: step instead of jumping when your form starts to slip.',
    ],
  ),
  GuideEntry(
    'High Knees',
    aliases: ['High Knee'],
    steps: [
      'Stand tall and run on the spot.',
      'Drive each knee up to hip height, pumping your arms.',
      'Stay light on the balls of your feet.',
    ],
    avoid: ['Leaning back.', 'Your knees only coming halfway up as you tire.'],
  ),
  GuideEntry(
    'Sprint in Place',
    aliases: ['Running in Place', 'Run in Place', 'Sprint on the Spot'],
    steps: [
      'Stand tall and run on the spot as fast as you can.',
      'Pump your arms hard and stay on the balls of your feet.',
      'Keep it up for the whole interval.',
    ],
    avoid: ['Leaning back.', 'Landing flat-footed.'],
  ),
  GuideEntry(
    'Bear Crawl',
    aliases: ['Bear Crawls'],
    steps: [
      'Start on all fours, then lift your knees an inch off the floor.',
      'Move forward by stepping your opposite hand and foot at the same time.',
      'Keep your back flat and your hips low.',
    ],
    avoid: ['Your hips rising high.', 'Big, rushed steps.'],
  ),
  GuideEntry(
    'Jumping Jacks',
    aliases: ['Jumping Jack', 'Star Jumps'],
    steps: [
      'Stand with your feet together and your arms at your sides.',
      'Jump your feet out wide while raising your arms overhead.',
      'Jump back to the start and keep a steady rhythm.',
    ],
    avoid: ['Landing flat-footed.', 'Locking your knees.'],
  ),
  GuideEntry(
    'Jump Rope',
    aliases: ['Skipping', 'Skipping Rope', 'Jumping Rope'],
    steps: [
      'Hold the handles at hip height with your elbows close to your sides.',
      'Turn the rope with your wrists, not your arms.',
      'Jump just high enough to clear it, landing on the balls of your feet.',
    ],
    avoid: ['Jumping too high.', 'Swinging the rope with your whole arms.'],
  ),

  // ── Cardio ─────────────────────────────────────────────────────────────
  GuideEntry(
    'Running',
    aliases: [
      'Run',
      'Easy Run',
      'Jog',
      'Jogging',
      'Treadmill',
      'Treadmill Run',
    ],
    steps: [
      'Warm up with five minutes of walking or easy jogging.',
      'Run tall with relaxed shoulders and your arms swinging forward and back.',
      'Land softly under your hips with short, quick steps.',
      'Keep a pace where you could still talk in short sentences, unless the plan asks for faster.',
    ],
    avoid: [
      'Overstriding, landing with your foot far in front of you.',
      'Starting too fast.',
      'Adding more than about 10% to your weekly distance at a time.',
    ],
  ),
  GuideEntry(
    'Walking',
    aliases: ['Walk', 'Brisk Walk', 'Incline Walk', 'Treadmill Walk'],
    steps: [
      'Walk tall with relaxed shoulders, looking ahead.',
      'Swing your arms naturally and roll from heel to toe.',
      'For a brisk walk, go fast enough to breathe harder while still being able to talk.',
    ],
    avoid: ['Hunching over.', 'Holding the treadmill rails on an incline.'],
  ),
  GuideEntry(
    'Cycling',
    aliases: ['Cycle', 'Bike', 'Stationary Bike', 'Exercise Bike', 'Spin Bike'],
    steps: [
      'Set the seat so your knee is only slightly bent at the bottom of each pedal stroke.',
      'Keep a smooth, steady cadence, around 80–90 pedal turns a minute, with relaxed shoulders.',
      'Adjust the resistance to match the effort the plan asks for.',
    ],
    avoid: ['A seat so low your knees ache.', 'Bouncing in the saddle.'],
  ),
  GuideEntry(
    'Rowing Machine',
    aliases: ['Rowing', 'Row Machine', 'Rower', 'Indoor Rowing', 'Erg'],
    steps: [
      'Strap your feet in, sit tall and hold the handle with straight arms.',
      'Drive with your legs first, then lean back slightly, then pull the handle to your lower ribs.',
      'Return in reverse: arms, then lean forward, then bend your knees.',
      'Keep a steady rhythm, taking about twice as long on the return as on the drive.',
    ],
    avoid: ['Pulling with your arms before your legs.', 'Rounding your back.'],
  ),
  GuideEntry(
    'Elliptical',
    aliases: ['Elliptical Trainer', 'Cross Trainer'],
    steps: [
      'Stand tall with your whole feet on the pedals.',
      'Push and pull with your arms and legs in a smooth rhythm.',
      'Adjust the resistance to match the effort the plan asks for.',
    ],
    avoid: ['Leaning on the handles.', 'Going so light you bounce.'],
  ),
  GuideEntry(
    'Swimming',
    aliases: ['Swim', 'Easy Swim'],
    steps: [
      'Pick a stroke you can hold comfortably, usually front crawl or breaststroke.',
      'Breathe out steadily under water and keep your strokes long and relaxed.',
      'Rest at the wall when you need to, then carry on at an easy pace.',
    ],
    avoid: ['Holding your breath.', 'Sprinting the first few lengths.'],
  ),
  GuideEntry(
    'Stair Climber',
    aliases: ['Stairmaster', 'Stair Machine', 'Stair Climbing'],
    steps: [
      'Stand tall with your whole foot on each step.',
      'Hold the rails only lightly, for balance.',
      'Keep a steady pace you can hold for the whole session.',
    ],
    avoid: ['Leaning on the rails.', 'Hunching over.'],
  ),
];

/// Guides for plan steps written as sentences, checked in order after the
/// exact names above. The patterns are specific enough not to catch real
/// exercise names ("Walking Lunges" has its own guide and wins first).
final List<PatternGuide> kPatternGuides = [
  PatternGuide(
    r'^\W*[×x]?\s*\d+\s*rounds?\b',
    const GuideEntry(
      'Rounds',
      steps: [
        'When you have done every exercise above, rest for 1–2 minutes.',
        'Then go through the whole circuit again from the first exercise.',
        'Repeat for the number of rounds shown.',
      ],
      avoid: ['Cutting the rest so short that your form falls apart.'],
    ),
  ),
  PatternGuide(
    r'warm[\s-]?up',
    const GuideEntry(
      'Warm-up',
      steps: [
        'Start easy and build the pace over the first few minutes.',
        'Aim to feel warm and breathe a little harder while still talking easily.',
        'If you are about to run, finish with a few leg swings or easy skips.',
      ],
      avoid: ['Skipping it to save time.', 'Going hard straight away.'],
    ),
  ),
  PatternGuide(
    r'cool[\s-]?down',
    const GuideEntry(
      'Cool-down',
      steps: [
        'Slow down to an easy jog or walk.',
        'Keep moving until your breathing and heart rate settle.',
        'Finish with some light stretches for your calves, thighs and hips if you like.',
      ],
      avoid: ['Stopping dead right after a hard effort.'],
    ),
  ),
  PatternGuide(
    r'zone\s*2|conversational|hr\s*max|heart rate',
    const GuideEntry(
      'Zone 2 cardio',
      steps: [
        'Keep the effort easy: about 60–70% of your maximum heart rate (roughly 220 minus your age).',
        'Use the talk test: you should be able to hold a conversation in full sentences.',
        'Any activity works (running, cycling, rowing, swimming or uphill walking) as long as the effort stays steady.',
        'Slow down when your heart rate creeps up, especially on hills.',
      ],
      avoid: [
        'Letting it turn into a hard workout.',
        'Going so easy you are barely breathing harder.',
      ],
    ),
  ),
  PatternGuide(
    r'\brun\b.*\bwalk\b|\bwalk\b.*\brun\b',
    const GuideEntry(
      'Run/walk intervals',
      steps: [
        'Run each running interval at an easy, conversational pace.',
        'Walk briskly during the walking intervals to recover, and keep moving.',
        'Use a timer or an interval app so you do not have to count.',
        'Repeat for the number of rounds shown.',
      ],
      avoid: [
        'Running the intervals too fast.',
        'Stopping completely during the walks.',
      ],
    ),
  ),
  PatternGuide(
    r'continuous run|\d+\s*min(ute)?s?\s+(easy\s+)?run\b',
    const GuideEntry(
      'Continuous run',
      steps: [
        'Start slower than you think you need to.',
        'Hold an easy pace where you could still talk in short sentences.',
        'If you need to, walk for a minute, then carry on running.',
        'Run tall with relaxed shoulders and short, quick steps.',
      ],
      avoid: ['Starting too fast.', 'Overstriding.'],
    ),
  ),
  PatternGuide(
    r'\bcardio\b',
    const GuideEntry(
      'Light cardio',
      steps: [
        'Pick any activity you enjoy: walking, cycling, swimming or the elliptical.',
        'Keep the effort easy, around 5 or 6 out of 10.',
        'Aim to finish feeling better than when you started.',
      ],
      avoid: ['Turning a recovery day into a hard session.'],
    ),
  ),
];
