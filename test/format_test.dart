import 'package:alarm_app/alarms/alarm.dart';
import 'package:alarm_app/app/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fmtLive', () {
    expect(fmtLive(const Duration(minutes: 5, seconds: 9)), '00:05:09');
    expect(fmtLive(const Duration(hours: 1, seconds: 1)), '01:00:01');
  });

  test('fmtTotal drops zero units', () {
    expect(fmtTotal(const Duration(seconds: 45)), '45s');
    expect(fmtTotal(const Duration(minutes: 10)), '10m');
    expect(
      fmtTotal(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1h 2m 3s',
    );
    expect(fmtTotal(const Duration(hours: 2, minutes: 42)), '2h 42m');
    expect(fmtTotal(const Duration(days: 10, hours: 4)), '1w 3d 4h');
  });

  test('fmtUntil rounds up to the minute', () {
    final now = DateTime(2026, 12, 16, 8);
    expect(fmtUntil(now.add(const Duration(seconds: 61)), now), '2m');
    expect(fmtUntil(now.add(const Duration(seconds: 20)), now), '20s');
  });

  test('fmtDays', () {
    expect(fmtDays(0), 'Once');
    expect(fmtDays(0x7F), 'Every day');
    expect(fmtDays(0x1F), 'Weekdays');
    expect(fmtDays(0x60), 'Weekends');
    expect(fmtDays(1 | 4), 'Mon, Wed');
  });

  test('fmtDay', () {
    final now = DateTime(2026, 12, 16, 8); // Wednesday
    expect(fmtDay(DateTime(2026, 12, 16, 9), now), 'Today');
    expect(fmtDay(DateTime(2026, 12, 17, 7), now), 'Tomorrow');
    expect(fmtDay(DateTime(2026, 12, 19, 7), now), 'Sat');
  });

  test('Alarm map round trip', () {
    const a = Alarm(
      id: 3,
      hour: 7,
      minute: 30,
      days: 0x1F,
      label: 'Work',
      crescendo: true,
      motion: Duration(minutes: 5),
    );
    final b = Alarm.fromMap(a.toMap());
    expect(b.toMap(), a.toMap());
  });

  test('RingState progress', () {
    final s = RingState({
      'active': true,
      'remainingMs': 2500,
      'targetMs': 10000,
    });
    expect(s.fraction, closeTo(0.75, 1e-9));
    expect(s.moved, const Duration(milliseconds: 7500));
  });
}
