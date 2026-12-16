# AlarmApp

Flutter (Android-only) alarm MVP: an alarm can only be turned off by keeping the phone in continuous motion for a per-alarm duration.

## Commands
- `flutter analyze` — must be clean
- `flutter test` — unit tests (motion logic is pure and fully testable)
- `flutter run` — run on a connected device (sensors don't work on most emulators)
- `flutter build apk --debug`

## Architecture
- `lib/main.dart` — `Alarm.init()`, listens to `Alarm.ringing` and pushes `RingScreen`.
- `lib/alarm_service.dart` — wraps the `alarm` package. Motion duration lives in each alarm's `payload` (`{"motionSeconds": n}`). Alarms are one-shot.
- `lib/motion/motion_detector.dart` — pure, clock-injected logic: averages user-accelerometer (gravity removed) and gyroscope over a 1 s window; hardware "stationary" event blocks weak motion. Progress resets if movement pauses longer than `grace` (2 s).
- `lib/motion/platform_motion.dart` + `android/.../MainActivity.kt` — channels `alarm_app/motion_events` (Android `TYPE_STATIONARY_DETECT` / `TYPE_MOTION_DETECT`, one-shot trigger sensors, re-armed after each fire) and `alarm_app/methods` (`availability`, `keepScreenOn`).
- `lib/screens/` — `HomeScreen` (list/add/swipe-delete, flask icon = 10 s test alarm), `RingScreen` (progress ring, back blocked).

## Rules
- Never add a way to stop a ringing alarm other than completing the motion (no notification stop button, `androidStopAlarmOnDismiss: false`, `androidStopAlarmOnTermination: false`).
- Keep `MotionDetector` free of Flutter/plugin imports so it stays unit-testable; add tests for any logic change.
- Plain Material 3 UI.

## Renaming
App label: `android:label` in `AndroidManifest.xml`. Package ID: `applicationId`/`namespace` in `android/app/build.gradle.kts` + Kotlin package path. Dart package: `name` in `pubspec.yaml` + imports.
