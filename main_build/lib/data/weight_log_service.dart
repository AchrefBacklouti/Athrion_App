import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/data/daily_tracking_service.dart';

/// One weigh-in, in the user's display unit.
class WeightEntry {
  final DateTime date;
  final double weight;
  const WeightEntry(this.date, this.weight);
}

/// Bodyweight log, stored on-device in the `weight_history` box (same
/// format as `SupabaseService.addLocalWeightRecord`). Entries are keyed by
/// user ID; without a signed-in profile they go under [localKey], so the
/// graph also works offline. At most one entry per day.
class WeightLogService {
  WeightLogService._();

  static const String boxName = 'weight_history';
  static const String localKey = 'local';

  /// Sample weigh-ins live under their own key (see MockDataService).
  static const String mockKey = '__mock__';
  static const double _lbsPerKg = 2.20462;

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  static String get _userKey =>
      UserProvider.instance.userProfile?.userId ?? localKey;

  /// 'kg' or 'lbs', from the profile.
  static String get unit =>
      UserProvider.instance.userProfile?.weightUnit?.toLowerCase() == 'lbs'
      ? 'lbs'
      : 'kg';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static List<Map> _raw(String key) {
    if (!Hive.isBoxOpen(boxName)) return const [];
    final list = Hive.box(boxName).get(key);
    return list is List ? list.whereType<Map>().toList() : const [];
  }

  static double _toUnit(double w, String? from) {
    final src = from?.toLowerCase() == 'lbs' ? 'lbs' : 'kg';
    if (src == unit) return w;
    return unit == 'lbs' ? w * _lbsPerKg : w / _lbsPerKg;
  }

  /// One entry per day (the latest logged), oldest first, in [unit].
  /// [days] limits it to the last N days up to the tracking date.
  /// [includeMock] adds sample weigh-ins on days the user hasn't logged.
  static List<WeightEntry> history({int? days, bool includeMock = true}) {
    final byDay = <DateTime, (DateTime, double)>{};
    void addAll(String key, {bool onlyNewDays = false}) {
      for (final m in _raw(key)) {
        final at = DateTime.tryParse(m['recorded_at']?.toString() ?? '');
        final w = (m['weight'] as num?)?.toDouble();
        if (at == null || w == null || w <= 0) continue;
        final day = _day(at);
        if (onlyNewDays && byDay.containsKey(day)) continue;
        final prev = byDay[day];
        if (prev == null || !at.isBefore(prev.$1)) {
          byDay[day] = (at, _toUnit(w, m['weight_unit']?.toString()));
        }
      }
    }

    addAll(_userKey);
    if (includeMock) addAll(mockKey, onlyNewDays: true);

    final today = _day(DailyTrackingService.trackingDate);
    final from = days == null ? null : today.subtract(Duration(days: days - 1));
    final list = [
      for (final e in byDay.entries)
        if ((from == null || !e.key.isBefore(from)) && !e.key.isAfter(today))
          WeightEntry(e.key, e.value.$2),
    ]..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// The user's own entry for [date], if any (sample data excluded).
  static double? entryOn(DateTime date) {
    final day = _day(date);
    for (final e in history(includeMock: false).reversed) {
      if (e.date == day) return e.weight;
    }
    return null;
  }

  /// Logs [weight] (in [unit]) for [date], replacing that day's entry.
  static Future<void> log(double weight, DateTime date) async {
    await init();
    final box = Hive.box(boxName);
    final day = _day(date);
    final kept = [
      for (final m in _raw(_userKey))
        if (DateTime.tryParse(m['recorded_at']?.toString() ?? '') case final at?
            when _day(at) != day)
          m,
    ];
    // Noon, so time zones never push it onto a neighbouring day.
    kept.add({
      'recorded_at': day.add(const Duration(hours: 12)).toIso8601String(),
      'weight': weight,
      'weight_unit': unit,
    });
    await box.put(_userKey, kept);
    changes.value++;
  }

  /// Writes sample weigh-ins (kg) under [mockKey].
  static Future<void> putMock(List<WeightEntry> entries) async {
    await init();
    await Hive.box(boxName).put(mockKey, [
      for (final e in entries)
        {
          'recorded_at': _day(
            e.date,
          ).add(const Duration(hours: 8)).toIso8601String(),
          'weight': e.weight,
          'weight_unit': 'kg',
        },
    ]);
    changes.value++;
  }

  static bool get hasMock => _raw(mockKey).isNotEmpty;

  /// Deletes every weigh-in that isn't sample data, for every user on this
  /// device.
  static Future<void> removeReal() async {
    await init();
    final box = Hive.box(boxName);
    final keys = box.keys.where((k) => k != mockKey).toList();
    if (keys.isEmpty) return;
    await box.deleteAll(keys);
    changes.value++;
  }

  static Future<void> removeMock() async {
    if (!hasMock) return;
    await Hive.box(boxName).delete(mockKey);
    changes.value++;
  }
}
