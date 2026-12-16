# Unsnooze Me

Flutter (Android-only) alarm MVP: an alarm can only be turned off by keeping the phone in continuous motion for a per-alarm duration.

## Commands
- `flutter analyze` — must be clean
- `flutter test` — Dart unit + layout tests
- `cd android && ./gradlew :app:testDebugUnitTest` — Kotlin unit tests (MotionTracker, AlarmTime)
- `flutter build apk --debug`, then `adb install -r build/app/outputs/flutter-apk/app-debug.apk` (phone is usually on wireless adb; sensors don't work on emulators)

## Behaviour
Works like a normal alarm clock except for how it ends. When an alarm fires it rings in the background (no full-screen takeover): alarm volume stream (`USAGE_ALARM`), alarm-usage vibration, transient audio focus (pauses music for the whole ring), quiet earpiece beeps instead of the ringtone during a call, optional 30 s crescendo. Phone still → rings + countdown paused. Phone moving → silent + countdown decreases. Countdown never resets; alarm ends at zero. One-shot alarms switch off after ringing; repeating ones re-arm.

## Architecture
All alarm logic is native Kotlin (`android/app/src/main/kotlin/com/puzzle4286/alarm_app/`) so it works with the app closed:
- `AlarmTime.kt` — pure next-trigger maths (days bitmask Mon = bit 0, 0 = once; DST-safe). Unit-tested.
- `Alarms.kt` — `StoredAlarm` (time, days, enabled, label, ringtone URI, vibrate, crescendo, motionSeconds), `AlarmStore` (SharedPreferences JSON `list.v2`), `AlarmScheduler` (`setAlarmClock`, test alarm), `AlarmReceiver` (fire → `RingService`; boot/update/time change → reschedule).
- `RingService.kt` — foreground service (mediaPlayback): MediaPlayer, vibration, audio focus, in-call beeps, crescendo, sensors (linear accel, gyro, `TYPE_STATIONARY_DETECT`/`TYPE_MOTION_DETECT`), wakelock, live notification. Persists state so a system restart resumes.
- `MotionTracker.kt` — pure motion logic (unit-tested).
- `MainActivity.kt` — channel `alarm_app/alarms` (list/save/delete/test/pickRingtone/ringtoneTitle/alarmVolume/setLauncherIcon) and event channel `alarm_app/ring_state`. Launcher icon swap (activity aliases `.LauncherFlat/Neon/Grayscale`) happens in `onStop`.
Flutter (`lib/`) is UI only, following the user's UI guide (house theme in `lib/app/theme/theme.dart`, settings in `lib/app/settings.dart`) with the deviations in `DECISIONS.md` (Google-Clock-style layout):
- `screens/alarms_screen.dart` — the main screen: AppBar with Settings icon, ringing status card, volume-off card, alarm cards, large centred + (time picker → new expanded card).
- `screens/alarm_card.dart` — expandable alarm card; each setting is a row (label, time, switch, weekdays, move-for duration, sound, vibrate, gradual volume, delete). Changes save immediately.
- `screens/dialogs.dart` — pop-ups: movement duration (h/m/s text boxes), label, delete confirmation.
- `screens/settings_screen.dart` — Appearance/Style/Accent, test alarm, About.

## Rules
- Never add a way to stop a ringing alarm other than completing the motion (no stop/snooze/dismiss action). No auto-silence timeout.
- Keep `MotionTracker`/`AlarmTime` free of Android imports; add tests for logic changes.
- Follow the UI guide skill for any UI work, except where `DECISIONS.md` says otherwise; record new deviations there. Layout test at 900×408 must pass.
- Bump `version` in pubspec.yaml (and `appVersion` in settings_tab.dart) for each release; build number must increase.

## Renaming
App label: `android:label` in `AndroidManifest.xml`. Package ID: `applicationId`/`namespace` in `android/app/build.gradle.kts` + Kotlin package path. Dart package: `name` in `pubspec.yaml` + imports.
