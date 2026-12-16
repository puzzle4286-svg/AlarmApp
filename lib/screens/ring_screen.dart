import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../alarm_service.dart';
import '../motion/motion_detector.dart';
import '../motion/platform_motion.dart';

/// Shown while an alarm rings. The only way out is to keep the phone moving
/// continuously for the alarm's motion duration.
class RingScreen extends StatefulWidget {
  const RingScreen({super.key, required this.alarm});

  final AlarmSettings alarm;

  @override
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen> {
  late final MotionDetector _detector;
  final _subs = <StreamSubscription<dynamic>>[];
  Timer? _ticker;
  Map<String, bool> _hw = const {};
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    _detector = MotionDetector(target: AlarmService.motionFor(widget.alarm));
    PlatformMotion.keepScreenOn(true);
    PlatformMotion.availability().then(
      (v) => mounted ? setState(() => _hw = v) : null,
    );

    _subs
      ..add(
        userAccelerometerEventStream(
          samplingPeriod: SensorInterval.gameInterval,
        ).listen(
          (e) => _detector.addAccelerometer(DateTime.now(), e.x, e.y, e.z),
        ),
      )
      ..add(
        gyroscopeEventStream(
          samplingPeriod: SensorInterval.gameInterval,
        ).listen((e) => _detector.addGyroscope(DateTime.now(), e.x, e.y, e.z)),
      )
      ..add(PlatformMotion.hardwareEvents.listen(_detector.onHardwareEvent));

    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  Future<void> _tick() async {
    _detector.tick(DateTime.now());
    if (mounted) setState(() {});
    if (_detector.isComplete && !_stopping) {
      _stopping = true;
      await Alarm.stop(widget.alarm.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    PlatformMotion.keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final remaining = _detector.target - _detector.progress;
    final moving = _detector.isMoving;

    return PopScope(
      canPop: _detector.isComplete,
      child: Scaffold(
        backgroundColor: moving
            ? scheme.primaryContainer
            : scheme.errorContainer,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  TimeOfDay.fromDateTime(widget.alarm.dateTime).format(context),
                  style: text.displayMedium,
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: _detector.fraction,
                        strokeWidth: 14,
                        backgroundColor: scheme.surface.withValues(alpha: 0.4),
                      ),
                      Center(
                        child: Text(_fmt(remaining), style: text.displaySmall),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Icon(
                  moving ? Icons.directions_walk : Icons.pan_tool_alt,
                  size: 48,
                ),
                const SizedBox(height: 8),
                Text(
                  moving
                      ? 'Keep moving!'
                      : 'Move the phone to turn off the alarm',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Stopping for more than 2 s resets the timer.',
                  style: text.bodyMedium,
                ),
                const Spacer(),
                Text(
                  'accel ${_detector.meanAccel().toStringAsFixed(2)} · '
                  'gyro ${_detector.meanGyro().toStringAsFixed(2)} · '
                  'hw ${_detector.hardwareState.name} '
                  '(stationary ${_hw['stationary'] == true ? '✓' : '✗'}, '
                  'motion ${_hw['motion'] == true ? '✓' : '✗'})',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
