import 'dart:async';

import 'package:flutter/material.dart';

import '../native_alarms.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<AlarmEntry> _alarms = [];
  RingState? _ring;
  StreamSubscription<RingState>? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _sub = NativeAlarms.ringState.listen((s) {
      final changed = s.active != (_ring?.active ?? false);
      setState(() => _ring = s);
      if (changed) _refresh(); // a fired alarm leaves the list
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final list = await NativeAlarms.list();
    if (mounted) setState(() => _alarms = list);
  }

  Future<void> _add(DateTime at, Duration motion) async {
    try {
      await NativeAlarms.add(at, motion);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not set alarm: $e')));
      }
    }
    await _refresh();
  }

  Future<void> _addAlarm() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;
    final motion = await showDialog<Duration>(
      context: context,
      builder: (_) => const _MotionDurationDialog(),
    );
    if (motion == null) return;
    await _add(NativeAlarms.nextOccurrence(time.hour, time.minute), motion);
  }

  @override
  Widget build(BuildContext context) {
    final ring = _ring;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alarms'),
        actions: [
          IconButton(
            tooltip: 'Test alarm in 10 s (30 s of motion)',
            icon: const Icon(Icons.science_outlined),
            onPressed: () => _add(
              DateTime.now().add(const Duration(seconds: 10)),
              const Duration(seconds: 30),
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          if (ring != null && ring.active) _RingCard(ring),
          if (_alarms.isEmpty && !(ring?.active ?? false))
            const Padding(
              padding: EdgeInsets.only(top: 120),
              child: Center(child: Text('No alarms. Tap + to add one.')),
            ),
          for (final a in _alarms)
            Dismissible(
              key: ValueKey(a.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Theme.of(context).colorScheme.errorContainer,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 24),
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) async {
                setState(() => _alarms.remove(a));
                await NativeAlarms.cancel(a.id);
              },
              child: ListTile(
                leading: const Icon(Icons.alarm),
                title: Text(
                  TimeOfDay.fromDateTime(a.time).format(context),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                subtitle: Text(
                  '${_fmtDate(a.time)} · move for ${fmtDuration(a.motion)}',
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addAlarm,
        tooltip: 'Add alarm',
        child: const Icon(Icons.add),
      ),
    );
  }

  String _fmtDate(DateTime d) {
    final now = DateTime.now();
    final diff = DateTime(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return '${d.day}.${d.month}.';
  }
}

class _RingCard extends StatelessWidget {
  const _RingCard(this.s);

  final RingState s;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final secs = (s.remaining.inMilliseconds / 1000).ceil();
    final left = '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
    return Card(
      margin: const EdgeInsets.all(16),
      color: s.moving ? scheme.primaryContainer : scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  s.moving ? Icons.directions_walk : Icons.notifications_active,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.moving ? 'Moving · silent' : 'Still · ringing',
                    style: text.titleMedium,
                  ),
                ),
                Text(left, style: text.headlineMedium),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: s.fraction),
            const SizedBox(height: 8),
            Text(
              s.moving
                  ? 'Countdown running. Stop and the alarm rings again.'
                  : 'Countdown paused. Move the phone to silence the alarm.',
            ),
            const SizedBox(height: 8),
            Text(
              'accel ${s.accel.toStringAsFixed(2)} · gyro ${s.gyro.toStringAsFixed(2)} · '
              'hw ${s.hw} (stationary ${s.hasStationary ? '✓' : '✗'}, '
              'motion ${s.hasMotion ? '✓' : '✗'})',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

String fmtDuration(Duration d) {
  if (d.inMinutes == 0) return '${d.inSeconds} s';
  final s = d.inSeconds % 60;
  return s == 0 ? '${d.inMinutes} min' : '${d.inMinutes} min $s s';
}

class _MotionDurationDialog extends StatefulWidget {
  const _MotionDurationDialog();

  @override
  State<_MotionDurationDialog> createState() => _MotionDurationDialogState();
}

class _MotionDurationDialogState extends State<_MotionDurationDialog> {
  static const _options = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
  ];
  Duration _selected = const Duration(minutes: 1);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Move for how long?'),
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final d in _options)
            ChoiceChip(
              label: Text(fmtDuration(d)),
              selected: d == _selected,
              onSelected: (_) => setState(() => _selected = d),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Set alarm'),
        ),
      ],
    );
  }
}
