# Decisions

Deviations from the house UI guide, at the user's request (2026-12-16):

- **No bottom NavigationBar.** One main screen (Alarms) with a Settings icon in the top-right AppBar; Settings opens as a pushed page.
- **Home has an AppBar** ("Alarms") to hold the Settings icon; no hero header. The ringing status is the first card instead and is the most prominent thing on screen while an alarm rings.
- **Layout follows Google Clock** (user-supplied reference): alarms are expandable cards with 24 px radius (not the M3 default) and every setting is a row inside the expanded card. Edits save immediately.
- **No bottom-sheet editor.** Create = large centred + button → time-picker pop-up → new card appears expanded. Single settings (label, movement duration) edit in small pop-up dialogs.
- **Chevron** is down when closed / up when open (as in the reference), not right/down.
- **Movement duration** is free hours/minutes/seconds (Cupertino timer wheels in a dialog) rather than fixed options.
