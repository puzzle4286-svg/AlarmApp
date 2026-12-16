# Unsnooze Me

An Android alarm clock (Flutter) that you can only turn off by **keeping your phone moving** for a set time — e.g. walk around for 5 minutes.

## How it works
Behaves like a normal alarm clock — repeat days, labels, your choice of alarm sound, vibration, gradually increasing volume, alarm volume, pauses music, quiet beeps while you're on a call — with one difference: there's no stop or snooze button.

- When it goes off it rings in the background (no full-screen takeover).
- While the phone is moving the alarm goes silent and the countdown runs. Stop moving and it rings again with the countdown paused (never reset).
- When the countdown reaches zero, the alarm ends.
- Motion is detected natively (accelerometer, gyroscope, and Android's stationary/motion detectors where available), so it works with the app closed or the screen locked.

## Run
```bash
flutter pub get
flutter run   # on a real Android device
```
Settings → Test alarm rings in 10 s and needs 30 s of motion.

## Permissions
Grant notifications on first launch so the countdown notification is visible.
