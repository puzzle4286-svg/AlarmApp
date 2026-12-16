# AlarmApp

An Android alarm clock (Flutter) that you can only turn off by **keeping your phone moving** for a set time — e.g. walk around for 5 minutes.

## How it works
- Set an alarm time and a motion duration (30 s – 10 min).
- When it goes off it rings in the background — no full-screen takeover, no stop or snooze button.
- While the phone is moving the alarm goes silent and the countdown runs. Stop moving and it rings again with the countdown paused (never reset).
- When the countdown reaches zero, the alarm ends.
- Motion is detected natively (accelerometer, gyroscope, and Android's stationary/motion detectors where available), so it works with the app closed or the screen locked.

## Run
```bash
flutter pub get
flutter run   # on a real Android device
```
Use the flask icon on the home screen to fire a test alarm in 10 s (30 s of motion).

## Permissions
Grant notifications on first launch so the countdown notification is visible.
