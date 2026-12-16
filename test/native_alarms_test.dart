import 'package:alarm_app/native_alarms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nextOccurrence rolls over to tomorrow', () {
    final now = DateTime(2026, 1, 1, 8, 0);
    expect(
      NativeAlarms.nextOccurrence(7, 30, now: now),
      DateTime(2026, 1, 2, 7, 30),
    );
    expect(
      NativeAlarms.nextOccurrence(9, 0, now: now),
      DateTime(2026, 1, 1, 9, 0),
    );
  });

  test('RingState fraction reflects progress', () {
    final s = RingState({
      'active': true,
      'remainingMs': 2500,
      'targetMs': 10000,
    });
    expect(s.fraction, closeTo(0.75, 1e-9));
  });
}
