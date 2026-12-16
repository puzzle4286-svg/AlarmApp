/// House duration and day formats (UI guide §10).
library;

/// Live clock: `0:05:09`.
String fmtLive(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = (s ~/ 3600).toString().padLeft(2, '0');
  final m = (s ~/ 60 % 60).toString().padLeft(2, '0');
  final sec = (s % 60).toString().padLeft(2, '0');
  return '$h:$m:$sec';
}

/// Totals: `45s`, `42m`, `2h 42m`, `1w 3d 4h`; zero units dropped.
String fmtTotal(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds < 0 ? 0 : d.inSeconds}s';
  final parts = <String>[
    if (d.inDays ~/ 7 > 0) '${d.inDays ~/ 7}w',
    if (d.inDays % 7 > 0) '${d.inDays % 7}d',
    if (d.inHours % 24 > 0) '${d.inHours % 24}h',
    if (d.inMinutes % 60 > 0) '${d.inMinutes % 60}m',
    if (d.inSeconds % 60 > 0) '${d.inSeconds % 60}s',
  ];
  return parts.join(' ');
}

/// Time until [t] from [now], rounded up to the minute: `9h 42m`.
String fmtUntil(DateTime t, DateTime now) {
  final secs = t.difference(now).inSeconds;
  if (secs < 60) return '${secs < 0 ? 0 : secs}s';
  return fmtTotal(Duration(minutes: (secs + 59) ~/ 60));
}

const dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Repeat days as words: Once, Every day, Weekdays, Weekends, Mon, Wed.
String fmtDays(int days) => switch (days) {
  0 => 'Once',
  0x7F => 'Every day',
  0x1F => 'Weekdays',
  0x60 => 'Weekends',
  _ => [
    for (var i = 0; i < 7; i++)
      if (days & (1 << i) != 0) dayShort[i],
  ].join(', '),
};

/// Today, Tomorrow, or a weekday name for the next week, else a date.
String fmtDay(DateTime t, DateTime now) {
  final diff = DateTime(
    t.year,
    t.month,
    t.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff < 7) return dayShort[t.weekday - 1];
  return '${t.day}.${t.month}.';
}
