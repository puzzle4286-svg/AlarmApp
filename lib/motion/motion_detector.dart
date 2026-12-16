import 'dart:collection';
import 'dart:math' as math;

/// Hardware significant-motion state reported by Android's
/// TYPE_STATIONARY_DETECT / TYPE_MOTION_DETECT sensors.
enum HardwareMotionState { unknown, moving, stationary }

class MotionThresholds {
  const MotionThresholds({
    this.accel = 0.8,
    this.gyro = 0.6,
    this.window = const Duration(seconds: 1),
    this.grace = const Duration(seconds: 2),
  });

  /// Mean linear acceleration (m/s², gravity removed) over [window].
  final double accel;

  /// Mean angular speed (rad/s) over [window].
  final double gyro;

  /// Sliding window the sensor samples are averaged over.
  final Duration window;

  /// How long movement may pause before progress resets to zero.
  final Duration grace;
}

class _Sample {
  _Sample(this.t, this.v);
  final DateTime t;
  final double v;
}

/// Pure, clock-injected logic that decides whether the phone is "in motion"
/// and accumulates continuous-motion progress toward [target].
///
/// Feed it sensor readings, then call [tick] periodically.
class MotionDetector {
  MotionDetector({
    required this.target,
    this.thresholds = const MotionThresholds(),
  });

  final Duration target;
  final MotionThresholds thresholds;

  final _accel = Queue<_Sample>();
  final _gyro = Queue<_Sample>();

  HardwareMotionState hardwareState = HardwareMotionState.unknown;
  Duration progress = Duration.zero;
  bool isMoving = false;
  DateTime? _lastTick;
  DateTime? _lastMovingAt;

  bool get isComplete => progress >= target;
  double get fraction => target.inMilliseconds == 0
      ? 1
      : (progress.inMilliseconds / target.inMilliseconds).clamp(0, 1);

  void addAccelerometer(DateTime t, double x, double y, double z) =>
      _push(_accel, t, math.sqrt(x * x + y * y + z * z));

  void addGyroscope(DateTime t, double x, double y, double z) =>
      _push(_gyro, t, math.sqrt(x * x + y * y + z * z));

  void onHardwareEvent(HardwareMotionState state) => hardwareState = state;

  double meanAccel() => _mean(_accel);
  double meanGyro() => _mean(_gyro);

  /// Advances the clock to [now], updating [isMoving] and [progress].
  void tick(DateTime now) {
    _trim(_accel, now);
    _trim(_gyro, now);

    final a = meanAccel();
    final g = meanGyro();
    final sensorMoving = a > thresholds.accel || g > thresholds.gyro;

    // The hardware stationary detector overrides weak readings; only strong
    // motion (2x threshold) or a hardware "motion" event clears it.
    if (hardwareState == HardwareMotionState.stationary &&
        (a > thresholds.accel * 2 || g > thresholds.gyro * 2)) {
      hardwareState = HardwareMotionState.moving;
    }
    isMoving = sensorMoving && hardwareState != HardwareMotionState.stationary;

    final last = _lastTick;
    _lastTick = now;
    if (last == null || isComplete) return;

    if (isMoving) {
      progress += now.difference(last);
      _lastMovingAt = now;
    } else if (_lastMovingAt == null ||
        now.difference(_lastMovingAt!) > thresholds.grace) {
      progress = Duration.zero;
    }
    if (progress > target) progress = target;
  }

  void _push(Queue<_Sample> q, DateTime t, double v) => q.add(_Sample(t, v));

  void _trim(Queue<_Sample> q, DateTime now) {
    final cutoff = now.subtract(thresholds.window);
    while (q.isNotEmpty && q.first.t.isBefore(cutoff)) {
      q.removeFirst();
    }
  }

  double _mean(Queue<_Sample> q) =>
      q.isEmpty ? 0 : q.fold<double>(0, (s, e) => s + e.v) / q.length;
}
