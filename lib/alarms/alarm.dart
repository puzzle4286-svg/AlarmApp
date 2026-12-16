/// One alarm, mirrored from the native store (Alarms.kt).
class Alarm {
  const Alarm({
    this.id = 0,
    required this.hour,
    required this.minute,
    this.days = 0,
    this.enabled = true,
    this.label = '',
    this.ringtone = '',
    this.vibrate = true,
    this.crescendo = false,
    this.motion = const Duration(minutes: 1),
    this.next,
  });

  factory Alarm.fromMap(Map<dynamic, dynamic> m) => Alarm(
    id: m['id'] as int,
    hour: m['hour'] as int,
    minute: m['minute'] as int,
    days: m['days'] as int? ?? 0,
    enabled: m['enabled'] as bool? ?? true,
    label: m['label'] as String? ?? '',
    ringtone: m['ringtone'] as String? ?? '',
    vibrate: m['vibrate'] as bool? ?? true,
    crescendo: m['crescendo'] as bool? ?? false,
    motion: Duration(seconds: m['motionSeconds'] as int? ?? 60),
    next: switch (m['nextMillis']) {
      final num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt()),
      _ => null,
    },
  );

  /// 0 = new alarm.
  final int id;
  final int hour, minute;

  /// Repeat days, Monday = bit 0 … Sunday = bit 6; 0 = rings once.
  final int days;
  final bool enabled;
  final String label;

  /// Ringtone URI; '' = the phone's default alarm sound.
  final String ringtone;
  final bool vibrate;

  /// Gradually increase the volume.
  final bool crescendo;

  /// Total movement needed to turn the alarm off.
  final Duration motion;

  /// Next ring time (enabled alarms only).
  final DateTime? next;

  Map<String, Object?> toMap() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'days': days,
    'enabled': enabled,
    'label': label,
    'ringtone': ringtone,
    'vibrate': vibrate,
    'crescendo': crescendo,
    'motionSeconds': motion.inSeconds,
  };

  Alarm copyWith({
    int? hour,
    int? minute,
    int? days,
    bool? enabled,
    String? label,
    String? ringtone,
    bool? vibrate,
    bool? crescendo,
    Duration? motion,
  }) => Alarm(
    id: id,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    days: days ?? this.days,
    enabled: enabled ?? this.enabled,
    label: label ?? this.label,
    ringtone: ringtone ?? this.ringtone,
    vibrate: vibrate ?? this.vibrate,
    crescendo: crescendo ?? this.crescendo,
    motion: motion ?? this.motion,
  );
}

/// Snapshot of a ringing alarm from the native RingService.
class RingState {
  RingState(Map<dynamic, dynamic> m)
    : active = m['active'] == true,
      moving = m['moving'] == true,
      inCall = m['inCall'] == true,
      label = m['label'] as String? ?? '',
      remaining = Duration(
        milliseconds: (m['remainingMs'] as num?)?.toInt() ?? 0,
      ),
      target = Duration(milliseconds: (m['targetMs'] as num?)?.toInt() ?? 0),
      accel = (m['accel'] as num?)?.toDouble() ?? 0,
      gyro = (m['gyro'] as num?)?.toDouble() ?? 0,
      hw = m['hw'] as String? ?? 'unknown',
      hasStationary = m['hasStationary'] == true,
      hasMotion = m['hasMotion'] == true;

  final bool active, moving, inCall, hasStationary, hasMotion;
  final String label, hw;
  final Duration remaining, target;
  final double accel, gyro;

  Duration get moved => target - remaining;

  double get fraction => target.inMilliseconds == 0
      ? 0
      : moved.inMilliseconds / target.inMilliseconds;
}
