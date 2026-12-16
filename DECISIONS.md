# Decisions

Deviations from the house UI guide, at the user's request (2026-12-16):

- **No bottom NavigationBar.** One main screen (Alarms) with a Settings icon in the top-right AppBar; Settings opens as a pushed page.
- **Home has an AppBar** ("Unsnooze Me") to hold the Settings icon; no hero header. The ringing status is the first card instead and is the most prominent thing on screen while an alarm rings.
- **Layout follows Google Clock** (user-supplied reference): alarms are expandable cards with 24 px radius (not the M3 default) and every setting is a row inside the expanded card. Edits save immediately.
- **No bottom-sheet editor.** Create = large centred + button → time-picker pop-up → new card appears expanded. Single settings (label, movement duration) edit in small pop-up dialogs.
- **Chevron** is down when closed / up when open (as in the reference), not right/down.
- **Movement duration** is free hours/minutes/seconds rather than fixed options.
- **Clock-style polish** (2026-12-16): alarm times use `displayLarge` w400 (bigger and lighter than the guide's hero style, as in the stock Clock); the add button is a circle; the expand chevron is a small 32 px circle; vibrate/gradual-volume checkboxes are round.
- **Movement duration** is typed into three boxes (h · m · s, hours up to 23), as in AnkiGate, instead of scroll wheels.
- **Live countdown** uses two-digit hours (`00:05:09`) in the ringing card and notification, at the user's request.
- **Ringing notification** body is a custom layout (title · text · bar) so the progress bar can take the app's theme colour; Android 15 ignores `setColor` for the standard bar.
