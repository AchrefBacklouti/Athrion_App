import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/data/step_counter_service.dart';

void main() {
  StepCounterState read(StepCounterState? s, int raw, String day) =>
      StepCounterState.next(s, raw, today: day);

  test('first reading starts at 0, later readings add up', () {
    var s = read(null, 5000, '2026-10-30');
    expect(s.steps, 0);
    s = read(s, 5120, '2026-10-30');
    expect(s.steps, 120);
  });

  test('new day starts from the last reading of the previous day', () {
    var s = read(null, 1000, '2026-10-29');
    s = read(s, 4000, '2026-10-29');
    expect(s.steps, 3000);
    // Walked 250 overnight / next morning while the app was closed.
    s = read(s, 4250, '2026-10-30');
    expect(s.day, '2026-10-30');
    expect(s.steps, 250);
  });

  test('reboot during the day keeps the count', () {
    var s = read(null, 10000, '2026-10-30');
    s = read(s, 12000, '2026-10-30');
    expect(s.steps, 2000);
    // Sensor reset to 0 by a reboot, then 300 more steps.
    s = read(s, 300, '2026-10-30');
    expect(s.steps, 2300);
    s = read(s, 500, '2026-10-30');
    expect(s.steps, 2500);
  });

  test('reboot overnight counts from 0 on the new day', () {
    var s = read(null, 8000, '2026-10-29');
    s = read(s, 9000, '2026-10-29');
    s = read(s, 400, '2026-10-30');
    expect(s.steps, 400);
  });

  test('state survives a save/load round trip', () {
    final s = read(read(null, 10, '2026-10-30'), 50, '2026-10-30');
    final loaded = StepCounterState.fromJson(s.toJson())!;
    expect(loaded.steps, 40);
    expect(StepCounterState.fromJson(null), isNull);
  });
}
