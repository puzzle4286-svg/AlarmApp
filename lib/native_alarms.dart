import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class AlarmEntry {
  AlarmEntry(this.id, this.time, this.motion);

  factory AlarmEntry.fromMap(Map<dynamic, dynamic> m) => AlarmEntry(
    m['id'] as int,
    DateTime.fromMillisecondsSinceEpoch((m['timeMillis'] as num).toInt()),
    Duration(seconds: m['motionSeconds'] as int),
  );

  final int id;
  final DateTime time;
  final Duration motion;
}

/// Snapshot of a ringing alarm from the native RingService.
class RingState {
  RingState(Map<dynamic, dynamic> m)
    : active = m['active'] == true,
      moving = m['moving'] == true,
      remaining = Duration(
        milliseconds: (m['remainingMs'] as num?)?.toInt() ?? 0,
      ),
      target = Duration(milliseconds: (m['targetMs'] as num?)?.toInt() ?? 0),
      accel = (m['accel'] as num?)?.toDouble() ?? 0,
      gyro = (m['gyro'] as num?)?.toDouble() ?? 0,
      hw = m['hw'] as String? ?? 'unknown',
      hasStationary = m['hasStationary'] == true,
      hasMotion = m['hasMotion'] == true;

  final bool active, moving, hasStationary, hasMotion;
  final Duration remaining, target;
  final double accel, gyro;
  final String hw;

  double get fraction => target.inMilliseconds == 0
      ? 0
      : 1 - remaining.inMilliseconds / target.inMilliseconds;
}

/// Bridge to the Kotlin side (Alarms.kt, RingService.kt via MainActivity.kt).
class NativeAlarms {
  static const _methods = MethodChannel('alarm_app/alarms');
  static const _ring = EventChannel('alarm_app/ring_state');

  static final Stream<RingState> ringState = _ring
      .receiveBroadcastStream()
      .map((e) => RingState(e as Map))
      .asBroadcastStream();

  static Future<void> requestPermissions() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  static Future<List<AlarmEntry>> list() async {
    final raw = await _methods.invokeListMethod<Map>('list') ?? const [];
    return raw.map(AlarmEntry.fromMap).toList();
  }

  static Future<void> add(DateTime at, Duration motion) =>
      _methods.invokeMethod('add', {
        'timeMillis': at.millisecondsSinceEpoch,
        'motionSeconds': motion.inSeconds,
      });

  static Future<void> cancel(int id) =>
      _methods.invokeMethod('cancel', {'id': id});

  /// Next occurrence of [hour]:[minute] from now.
  static DateTime nextOccurrence(int hour, int minute, {DateTime? now}) {
    final n = now ?? DateTime.now();
    var t = DateTime(n.year, n.month, n.day, hour, minute);
    if (!t.isAfter(n)) t = t.add(const Duration(days: 1));
    return t;
  }
}
