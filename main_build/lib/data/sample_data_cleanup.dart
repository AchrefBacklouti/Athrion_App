import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/body_measurement_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/weight_log_service.dart';

/// Removes the sample data that earlier development builds generated
/// (workouts tagged `mock: true`, sample weigh-ins and measurements), so
/// devices that ran those builds go back to showing only real data.
///
/// Only tagged sample data is touched. Does nothing once it's gone.
class SampleDataCleanup {
  SampleDataCleanup._();

  static const String _legacyMetaBox = 'mock_data_meta';

  /// Run at startup after the data services are initialised and before
  /// AchievementService. Returns true if sample workouts were removed, in
  /// which case achievements they unlocked should be revoked
  /// (`AchievementService.revokeUnearned`).
  static Future<bool> run() async {
    if (await Hive.boxExists(_legacyMetaBox)) {
      await Hive.deleteBoxFromDisk(_legacyMetaBox);
    }

    final sampleSessions = DailyTrackingService.mockSessionTimes();
    if (sampleSessions.isNotEmpty) {
      // Recovery states those sample sessions set.
      await MuscleRecoveryService.forgetSessionsAt(sampleSessions);
      await DailyTrackingService.removeMockWorkouts();
    }
    await WeightLogService.removeMock();
    await BodyMeasurementService.removeMock();
    return sampleSessions.isNotEmpty;
  }
}
