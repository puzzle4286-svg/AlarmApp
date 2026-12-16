# AlarmApp

Flutter (Android-only) alarm MVP: an alarm can only be turned off by keeping the phone in continuous motion for a per-alarm duration.

## Commands
- `flutter analyze` — must be clean
- `flutter test` — Dart unit tests
- `cd android && ./gradlew :app:testDebugUnitTest` — Kotlin unit tests (MotionTracker)
- `flutter build apk --debug`, then `adb install -r build/app/outputs/flutter-apk/app-debug.apk` (phone is usually on wireless adb; sensors don't work on emulators)

## Behaviour
When an alarm fires it rings in the background (no full-screen takeover). Phone still → alarm sounds + countdown paused. Phone moving → silent + countdown decreases. Countdown never resets; alarm ends when it reaches zero.

## Architecture
All alarm logic is native Kotlin (`android/app/src/main/kotlin/com/puzzle4286/alarm_app/`) so it works with the app closed:
- `Alarms.kt` — `AlarmStore` (SharedPreferences JSON), `AlarmScheduler` (`setAlarmClock`), `AlarmReceiver` (fire → `RingService`; boot/update → reschedule).
- `RingService.kt` — foreground service (mediaPlayback): default alarm sound via MediaPlayer + vibration, linear-accel/gyro listeners, `TYPE_STATIONARY_DETECT`/`TYPE_MOTION_DETECT` trigger sensors (re-armed after each fire), partial wakelock, live notification. Persists remaining time so a system restart resumes.
- `MotionTracker.kt` — pure logic (unit-tested): 1 s mean of accel/gyro vs thresholds; hardware stationary blocks weak motion.
- `MainActivity.kt` — channels `alarm_app/alarms` (list/add/cancel) and `alarm_app/ring_state` (live state events).
Flutter (`lib/`) is UI only: `native_alarms.dart` bridge, `screens/home_screen.dart` (alarm list, status card while ringing, flask icon = test alarm in 10 s with 30 s motion).

## Rules
- Never add a way to stop a ringing alarm other than completing the motion (no stop/snooze/dismiss action).
- Keep `MotionTracker` free of Android imports; add tests for any logic change.
- Plain Material 3 UI.

## Renaming
App label: `android:label` in `AndroidManifest.xml`. Package ID: `applicationId`/`namespace` in `android/app/build.gradle.kts` + Kotlin package path. Dart package: `name` in `pubspec.yaml` + imports.
