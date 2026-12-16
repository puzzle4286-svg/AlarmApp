import 'dart:convert';

import 'package:alarm/alarm.dart';
import 'package:permission_handler/permission_handler.dart';

/// Thin wrapper over the `alarm` package. The required motion duration is
/// stored in each alarm's payload.
class AlarmService {
  static Future<void> requestPermissions() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
    if (await Permission.scheduleExactAlarm.isDenied) {
      await Permission.scheduleExactAlarm.request();
    }
  }

  static Future<void> schedule({
    required DateTime at,
    required Duration motion,
  }) async {
    final id = at.millisecondsSinceEpoch ~/ 1000 % 2147483647;
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: id,
        dateTime: at,
        assetAudioPath: null, // device default alarm sound
        loopAudio: true,
        vibrate: true,
        androidFullScreenIntent: true,
        warningNotificationOnKill: false,
        // Killing the app must not be a way out.
        androidStopAlarmOnTermination: false,
        volumeSettings: const VolumeSettings.fixed(
          volume: 0.8,
          volumeEnforced: true,
        ),
        notificationSettings: const NotificationSettings(
          title: 'Alarm',
          body: 'Open the app and keep moving to turn it off',
          stopButton: null, // no way to stop except by moving
          androidStopAlarmOnDismiss: false,
        ),
        payload: jsonEncode({'motionSeconds': motion.inSeconds}),
      ),
    );
  }

  static Duration motionFor(AlarmSettings a) {
    try {
      final secs =
          (jsonDecode(a.payload ?? '{}') as Map)['motionSeconds'] as int?;
      return Duration(seconds: secs ?? 60);
    } catch (_) {
      return const Duration(seconds: 60);
    }
  }

  /// Next occurrence of [hour]:[minute] from now.
  static DateTime nextOccurrence(int hour, int minute, {DateTime? now}) {
    final n = now ?? DateTime.now();
    var t = DateTime(n.year, n.month, n.day, hour, minute);
    if (!t.isAfter(n)) t = t.add(const Duration(days: 1));
    return t;
  }
}
