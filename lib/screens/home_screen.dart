import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/material.dart';

import '../alarm_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<AlarmSettings> _alarms = [];
  StreamSubscription<AlarmSet>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = Alarm.scheduled.listen((set) {
      final list = set.alarms.toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
      if (mounted) setState(() => _alarms = list);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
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
    await AlarmService.schedule(
      at: AlarmService.nextOccurrence(time.hour, time.minute),
      motion: motion,
    );
  }

  Future<void> _quickTest() => AlarmService.schedule(
    at: DateTime.now().add(const Duration(seconds: 10)),
    motion: const Duration(seconds: 15),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alarms'),
        actions: [
          IconButton(
            tooltip: 'Test alarm in 10 s (15 s of motion)',
            icon: const Icon(Icons.science_outlined),
            onPressed: _quickTest,
          ),
        ],
      ),
      body: _alarms.isEmpty
          ? const Center(child: Text('No alarms. Tap + to add one.'))
          : ListView.builder(
              itemCount: _alarms.length,
              itemBuilder: (context, i) {
                final a = _alarms[i];
                final t = TimeOfDay.fromDateTime(a.dateTime);
                return Dismissible(
                  key: ValueKey(a.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Theme.of(context).colorScheme.errorContainer,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    child: const Icon(Icons.delete_outline),
                  ),
                  onDismissed: (_) => Alarm.stop(a.id),
                  child: ListTile(
                    leading: const Icon(Icons.alarm),
                    title: Text(
                      t.format(context),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    subtitle: Text(
                      '${_fmtDate(a.dateTime)} · move for ${_fmtDuration(AlarmService.motionFor(a))}',
                    ),
                  ),
                );
              },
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
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return '${d.day}.${d.month}.';
  }
}

String _fmtDuration(Duration d) {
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
              label: Text(_fmtDuration(d)),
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
