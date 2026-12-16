import 'package:flutter/services.dart';

import 'motion_detector.dart';

/// Bridge to MainActivity.kt: Android's one-shot stationary/motion detect
/// sensors, plus keep-screen-on while the alarm rings.
class PlatformMotion {
  static const _events = EventChannel('alarm_app/motion_events');
  static const _methods = MethodChannel('alarm_app/methods');

  static Stream<HardwareMotionState> get hardwareEvents =>
      _events.receiveBroadcastStream().map(
        (e) => switch (e) {
          'motion' => HardwareMotionState.moving,
          'stationary' => HardwareMotionState.stationary,
          _ => HardwareMotionState.unknown,
        },
      );

  /// Which hardware detectors this device has: {stationary: bool, motion: bool}.
  static Future<Map<String, bool>> availability() async {
    try {
      final m = await _methods.invokeMapMethod<String, bool>('availability');
      return m ?? const {};
    } on PlatformException {
      return const {};
    }
  }

  static Future<void> keepScreenOn(bool on) async {
    try {
      await _methods.invokeMethod('keepScreenOn', on);
    } on MissingPluginException {
      // Not on Android (e.g. tests).
    }
  }
}
