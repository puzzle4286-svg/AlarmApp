import 'package:flutter/services.dart';

import 'alarm.dart';

/// Bridge to the Kotlin side (MainActivity.kt → Alarms.kt, RingService.kt).
class NativeAlarms {
  static const _methods = MethodChannel('alarm_app/alarms');
  static const _ring = EventChannel('alarm_app/ring_state');

  /// Live ring state; each listen re-sends the current state. One listener
  /// at a time (the native side keeps a single sink).
  static Stream<RingState> get ringState =>
      _ring.receiveBroadcastStream().map((e) => RingState(e as Map));

  static Future<List<Alarm>> list() async {
    final raw = await _methods.invokeListMethod<Map>('list') ?? const [];
    return raw.map(Alarm.fromMap).toList();
  }

  static Future<Alarm> save(Alarm a) async =>
      Alarm.fromMap((await _methods.invokeMapMethod('save', a.toMap()))!);

  static Future<void> delete(int id) =>
      _methods.invokeMethod('delete', {'id': id});

  /// Rings in [inSeconds] with [a]'s sound settings, without saving it.
  static Future<void> test(Alarm a, {int inSeconds = 10}) =>
      _methods.invokeMethod('test', {...a.toMap(), 'inSeconds': inSeconds});

  /// Opens the system sound picker; null when cancelled.
  static Future<({String uri, String title})?> pickRingtone(
    String current,
  ) async {
    final m = await _methods.invokeMapMethod<String, String>('pickRingtone', {
      'uri': current,
    });
    return m == null ? null : (uri: m['uri']!, title: m['title']!);
  }

  static Future<String> ringtoneTitle(String uri) async =>
      await _methods.invokeMethod<String>('ringtoneTitle', {'uri': uri}) ??
      'Default';

  /// Alarm stream volume, 0–1.
  static Future<double> alarmVolume() async =>
      await _methods.invokeMethod<double>('alarmVolume') ?? 1;

  /// Colour for the ringing notification (its progress bar), as ARGB.
  static Future<void> setNotificationColor(Color c) =>
      _methods.invokeMethod('setNotificationColor', {'argb': c.toARGB32()});

  /// Switches the launcher icon to the style's version (applied when the
  /// app leaves the screen).
  static Future<void> setLauncherIcon(String style) =>
      _methods.invokeMethod('setLauncherIcon', {'style': style});
}
