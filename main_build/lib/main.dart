import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Theme/theme_provider.dart';
import 'package:main_build/Theme/theme_scope.dart';
import 'package:main_build/Views/auth/loading_page.dart';
import 'package:main_build/Views/auth/welcome_page.dart';
import 'package:main_build/Views/auth/login_page.dart';
import 'package:main_build/Views/auth/signup_page.dart';
import 'package:main_build/Views/main_app/home_page.dart';
import 'package:main_build/data/local_plan_service.dart';
import 'package:main_build/data/exercise_cache_service.dart';
import 'package:main_build/data/exercise_guide_service.dart';
import 'package:main_build/data/workout_progress_service.dart';
import 'package:main_build/config/app_environment.dart';
import 'package:main_build/data/supabase_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/sample_data_cleanup.dart';
import 'package:main_build/data/weight_log_service.dart';
import 'package:main_build/data/tip_of_the_day_service.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/data/challenge_claim_service.dart';
import 'package:main_build/data/avatar_service.dart';
import 'package:main_build/data/step_counter_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppEnvironment.load();
  await Hive.initFlutter();
  await SupabaseService.initialize(); // opens Supabase + app_config Hive box
  await LocalPlanService.init();
  await ExerciseCacheService.init();
  await ExerciseGuideService.init();
  await WorkoutProgressService.init();
  await DailyTrackingService.init();
  await MuscleRecoveryService.init();
  await BodyMeasurementService.init();
  await WeightLogService.init();
  // Deletes sample data left by earlier development builds.
  final removedSamples = await SampleDataCleanup.run();
  await TipOfTheDayService.init();
  await ChallengeClaimService.init();
  await AchievementService.init();
  if (removedSamples) await AchievementService.revokeUnearned();
  await AvatarService.init();
  await StepCounterService.init();
  runApp(CorelyApp());
}

class CorelyApp extends StatefulWidget {
  const CorelyApp({super.key});

  @override
  State<CorelyApp> createState() => _CorelyAppState();
}

class _CorelyAppState extends State<CorelyApp> with WidgetsBindingObserver {
  final ThemeProvider _themeProvider = ThemeProvider();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(DailyTrackingService.refreshCurrentStreak());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeProvider,
      builder: (context, _) {
        return ThemeScope(
          controller: _themeProvider,
          child: MaterialApp(
            title: 'Corely',
            debugShowCheckedModeBanner: false,
            theme: ThemeData.light().copyWith(
              extensions: [CorelyColors.light()],
            ),
            darkTheme: ThemeData.dark().copyWith(
              extensions: [CorelyColors.dark()],
            ),
            themeMode: _themeProvider.themeMode,
            initialRoute: '/',
            routes: {
              '/': (context) => const LoadingPage(),
              '/welcome': (context) => StartPage(),
              '/signup': (context) => const SignUpPage(),
              '/login': (context) => const LoginPage(),
              '/home': (context) => const MainShellPage(),
            },
          ),
        );
      },
    );
  }
}
