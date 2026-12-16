# AlarmApp

An Android alarm clock (Flutter) that you can only turn off by **keeping your phone moving** for a set time — e.g. walk around for 5 minutes.

## How it works
- Set an alarm time and a motion duration (30 s – 10 min).
- When it rings, the app opens over the lock screen. There's no stop/snooze button.
- Motion is detected from the accelerometer and gyroscope, plus Android's hardware stationary/motion detectors where available.
- Stop moving for more than 2 s and the timer resets.

## Run
```bash
flutter pub get
flutter run   # on a real Android device
```
Use the flask icon on the home screen to fire a test alarm in 10 s (15 s of motion).

## Permissions
On first launch grant notifications and "Alarms & reminders". On Android 14+ also allow full-screen notifications for AlarmApp in system settings if the alarm doesn't open over the lock screen.
