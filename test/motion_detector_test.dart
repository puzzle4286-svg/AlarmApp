import 'package:alarm_app/alarm_service.dart';
import 'package:alarm_app/motion/motion_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 7);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  /// Simulates [fromMs, toMs) at 200 ms ticks with 50 ms sensor samples.
  void run(
    MotionDetector d,
    int fromMs,
    int toMs, {
    double accel = 0,
    double gyro = 0,
  }) {
    for (var ms = fromMs; ms < toMs; ms += 50) {
      d.addAccelerometer(at(ms), accel, 0, 0);
      d.addGyroscope(at(ms), gyro, 0, 0);
      if (ms % 200 == 0) d.tick(at(ms));
    }
  }

  test('continuous motion completes the target', () {
    final d = MotionDetector(target: const Duration(seconds: 10));
    run(d, 0, 12000, accel: 2);
    expect(d.isComplete, isTrue);
  });

  test('a still phone makes no progress', () {
    final d = MotionDetector(target: const Duration(seconds: 10));
    run(d, 0, 12000, accel: 0.05, gyro: 0.02);
    expect(d.progress, Duration.zero);
    expect(d.isMoving, isFalse);
  });

  test('gyroscope rotation alone counts as motion', () {
    final d = MotionDetector(target: const Duration(seconds: 5));
    run(d, 0, 6000, gyro: 1.5);
    expect(d.isComplete, isTrue);
  });

  test('a short pause within grace keeps progress', () {
    final d = MotionDetector(target: const Duration(seconds: 30));
    run(d, 0, 5000, accel: 2);
    final before = d.progress;
    run(d, 5000, 6500); // 1.5 s still, but window still averages some motion
    run(d, 6500, 8000, accel: 2);
    expect(d.progress, greaterThan(before));
  });

  test('stopping longer than grace resets progress', () {
    final d = MotionDetector(target: const Duration(seconds: 30));
    run(d, 0, 5000, accel: 2);
    run(d, 5000, 10000); // 5 s still
    expect(d.progress, Duration.zero);
  });

  test('hardware stationary event blocks weak motion', () {
    final d = MotionDetector(target: const Duration(seconds: 10));
    d.onHardwareEvent(HardwareMotionState.stationary);
    run(d, 0, 3000, accel: 1.0); // above threshold, below 2x
    expect(d.isMoving, isFalse);
    expect(d.progress, Duration.zero);
  });

  test('strong motion clears hardware stationary', () {
    final d = MotionDetector(target: const Duration(seconds: 10));
    d.onHardwareEvent(HardwareMotionState.stationary);
    run(d, 0, 3000, accel: 3);
    expect(d.hardwareState, HardwareMotionState.moving);
    expect(d.isMoving, isTrue);
  });

  test('nextOccurrence rolls over to tomorrow', () {
    final now = DateTime(2026, 1, 1, 8, 0);
    expect(
      AlarmService.nextOccurrence(7, 30, now: now),
      DateTime(2026, 1, 2, 7, 30),
    );
    expect(
      AlarmService.nextOccurrence(9, 0, now: now),
      DateTime(2026, 1, 1, 9, 0),
    );
  });
}
