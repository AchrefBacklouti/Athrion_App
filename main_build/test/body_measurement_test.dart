import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:main_build/data/body_measurement_service.dart';

BodyMeasurement measure(DateTime date, Map<MeasureSite, double> v) =>
    BodyMeasurement(
      date: date,
      readings: {
        for (final e in v.entries) e.key: [e.value],
      },
    );

final d1 = DateTime(2026, 9, 1);
final d2 = DateTime(2026, 10, 1);
final d3 = DateTime(2026, 11, 1);

void main() {
  test('a session averages its readings', () {
    final m = BodyMeasurement(
      date: d1,
      readings: {
        MeasureSite.armLeft: [35, 35.4, 35.2],
      },
    );
    expect(m[MeasureSite.armLeft], closeTo(35.2, 1e-9));
    final round = BodyMeasurement.fromMap(m.toMap())!;
    expect(round.readings[MeasureSite.armLeft], [35, 35.4, 35.2]);
  });

  group('asymmetryFlags', () {
    test('within tape error is not flagged', () {
      final flags = asymmetryFlags([
        measure(d1, {MeasureSite.armLeft: 35, MeasureSite.armRight: 35.5}),
      ]);
      expect(flags, isEmpty);
    });

    test('seen once: flagged but not persistent', () {
      final flags = asymmetryFlags([
        measure(d1, {MeasureSite.armLeft: 35, MeasureSite.armRight: 35}),
        measure(d2, {MeasureSite.armLeft: 36.5, MeasureSite.armRight: 35}),
      ]);
      expect(flags.single.limb, 'Arm');
      expect(flags.single.largerSide, Side.left);
      expect(flags.single.persistent, isFalse);
    });

    test('same side in consecutive sessions is persistent', () {
      final flags = asymmetryFlags([
        measure(d1, {MeasureSite.thighLeft: 55, MeasureSite.thighRight: 57}),
        measure(d2, {MeasureSite.thighLeft: 55, MeasureSite.thighRight: 57.5}),
      ]);
      expect(flags.single.largerSide, Side.right);
      expect(flags.single.persistent, isTrue);
    });

    test('a flip between sides is not persistent', () {
      final flags = asymmetryFlags([
        measure(d1, {MeasureSite.calfLeft: 40, MeasureSite.calfRight: 38}),
        measure(d2, {MeasureSite.calfLeft: 38, MeasureSite.calfRight: 40}),
      ]);
      expect(flags.single.persistent, isFalse);
    });
  });

  group('trends', () {
    test('change from the oldest to the latest reading', () {
      final t = measurementTrends([
        measure(d1, {MeasureSite.armLeft: 35, MeasureSite.waist: 80}),
        measure(d3, {MeasureSite.armLeft: 36, MeasureSite.waist: 80}),
      ]);
      expect(t[MeasureSite.armLeft]!.change, closeTo(1, 1e-9));
      expect(limbGainsSuspect(t), isFalse);
    });

    test('waist growing as fast as limbs is suspect', () {
      final t = measurementTrends([
        measure(d1, {MeasureSite.armLeft: 35, MeasureSite.waist: 80}),
        measure(d3, {MeasureSite.armLeft: 35.7, MeasureSite.waist: 82}),
      ]);
      expect(limbGainsSuspect(t), isTrue);
    });
  });

  test('proportions use the latest session and show the change', () {
    final p = proportions([
      measure(d1, {MeasureSite.shoulders: 110, MeasureSite.waist: 85}),
      measure(d3, {
        MeasureSite.shoulders: 115,
        MeasureSite.waist: 82,
        MeasureSite.wrist: 17,
      }),
    ], heightCm: 180);
    final sw = p.firstWhere((r) => r.label == 'Shoulders : waist');
    expect(sw.value, closeTo(115 / 82, 1e-9));
    expect(sw.previous, closeTo(110 / 85, 1e-9));
    expect(p.map((r) => r.label), contains('Waist : height'));
    expect(p.map((r) => r.label), isNot(contains('Arm : wrist')));
  });

  test('heightInCm handles feet and rejects nonsense', () {
    expect(heightInCm(180, 'cm'), 180);
    expect(heightInCm(6, 'ft'), closeTo(182.88, 0.01));
    expect(heightInCm(5, 'cm'), isNull);
    expect(heightInCm(null, null), isNull);
  });

  group('service', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('measurements-');
      Hive.init(dir.path);
      await BodyMeasurementService.init();
    });
    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('saves, replaces the same day and lists oldest first', () async {
      await BodyMeasurementService.save(
        date: d2,
        readings: {
          MeasureSite.waist: [80, 81],
        },
      );
      await BodyMeasurementService.save(
        date: d1,
        readings: {
          MeasureSite.waist: [82],
        },
      );
      await BodyMeasurementService.save(
        date: d2,
        readings: {
          MeasureSite.waist: [79],
          MeasureSite.chest: [0], // ignored
        },
        bodyFatPercent: 18,
      );
      final h = BodyMeasurementService.history();
      expect(h.map((m) => m.date), [d1, d2]);
      expect(h.last[MeasureSite.waist], 79);
      expect(h.last[MeasureSite.chest], isNull);
      expect(h.last.bodyFatPercent, 18);
    });
  });
}
