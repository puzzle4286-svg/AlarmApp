import 'dart:async';

import 'package:flutter/material.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/format.dart';
import '../app/theme/theme.dart';
import 'alarm_editor.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Home tab: hero header (ringing state or next alarm) → alarm cards →
/// "Add alarm" pinned at the bottom.
class AlarmsTab extends StatefulWidget {
  const AlarmsTab({super.key});

  @override
  State<AlarmsTab> createState() => _AlarmsTabState();
}

class _AlarmsTabState extends State<AlarmsTab> with WidgetsBindingObserver {
  List<Alarm> _alarms = [];
  RingState? _ring;
  bool _volumeOff = false;
  DateTime _now = DateTime.now();
  StreamSubscription<RingState>? _sub;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _sub = NativeAlarms.ringState.listen((s) {
      final changed = s.active != (_ring?.active ?? false);
      setState(() => _ring = s);
      if (changed) _refresh(); // a fired one-shot alarm switches off
    }, onError: (_) {});
    _clock = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refresh() => _guard(() async {
    final list = await NativeAlarms.list();
    final volume = await NativeAlarms.alarmVolume();
    if (mounted) {
      setState(() {
        _alarms = list;
        _volumeOff = volume == 0;
      });
    }
  });

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not complete that: $e')));
      }
    }
  }

  Future<void> _save(Alarm a) => _guard(() async {
    final saved = await NativeAlarms.save(a);
    await _refresh();
    final next = saved.next;
    if (next != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm set for ${fmtUntil(next, DateTime.now())} from now.',
          ),
        ),
      );
    }
  });

  Future<void> _edit([Alarm? existing]) async {
    final result = await showAlarmEditor(context, existing);
    switch (result) {
      case EditorSave(:final alarm):
        await _save(alarm);
      case EditorDelete(:final id):
        await _guard(() => NativeAlarms.delete(id));
        await _refresh();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final header = _Header(
            ring: _ring,
            alarms: _alarms,
            now: _now,
            volumeOff: _volumeOff,
          );
          final list = _AlarmList(
            alarms: _alarms,
            now: _now,
            onTap: _edit,
            onToggle: (a, on) => _save(a.copyWith(enabled: on)),
          );
          final add = Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                label: const Text('Add alarm'),
              ),
            ),
          );

          if (box.maxWidth > box.maxHeight) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: box.maxWidth - 280,
                            child: header,
                          ),
                        ),
                      ),
                      list,
                    ],
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [add],
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: header),
                    list,
                  ],
                ),
              ),
              add,
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.ring,
    required this.alarms,
    required this.now,
    required this.volumeOff,
  });

  final RingState? ring;
  final List<Alarm> alarms;
  final DateTime now;
  final bool volumeOff;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final r = ring;

    final String state;
    final String hero;
    final List<Widget> below;

    if (r != null && r.active) {
      state = r.moving
          ? 'Moving · alarm silent'
          : r.inCall
          ? 'Still · beeping (you are on a call)'
          : 'Still · alarm ringing';
      hero = fmtLive(r.remaining);
      final pct = (r.fraction * 100).floor();
      below = [
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: r.fraction, minHeight: 8),
        ),
        const SizedBox(height: 4),
        Text(
          '${fmtTotal(r.moved)} of ${fmtTotal(r.target)} · $pct% · '
          '${r.moving ? 'countdown running' : 'countdown paused'}',
          style: text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFeatures: _tabular,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Sensors: accel ${r.accel.toStringAsFixed(2)} · gyro '
          '${r.gyro.toStringAsFixed(2)} · hardware ${r.hw} '
          '(still ${r.hasStationary ? 'yes' : 'no'}, motion '
          '${r.hasMotion ? 'yes' : 'no'})',
          style: text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFeatures: _tabular,
          ),
        ),
      ];
    } else {
      final next = alarms
          .where((a) => a.enabled && a.next != null)
          .map((a) => (a, a.next!))
          .fold<(Alarm, DateTime)?>(
            null,
            (best, x) => best == null || x.$2.isBefore(best.$2) ? x : best,
          );
      if (next == null) {
        state = 'No alarms on';
        hero = '–';
        below = [
          Text(
            'Add an alarm below.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ];
      } else {
        final (alarm, at) = next;
        state = alarm.label.isEmpty ? 'Next alarm' : 'Next · ${alarm.label}';
        hero = TimeOfDay.fromDateTime(at).format(context);
        below = [
          Text(
            '${fmtDay(at, now)} · in ${fmtUntil(at, now)} · '
            'move ${fmtTotal(alarm.motion)}',
            style: text.titleMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: _tabular,
            ),
          ),
        ];
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(state, style: text.titleMedium),
          Text(
            hero,
            style: text.displayMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: scheme.primary,
              fontFeatures: _tabular,
              shadows: Neon.textGlow(context, scheme.primary),
            ),
          ),
          ...below,
          if (volumeOff) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.volume_off, size: 16, color: scheme.error),
                const SizedBox(width: 4),
                Text(
                  'Alarm volume is off. Alarms will only vibrate.',
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AlarmList extends StatelessWidget {
  const _AlarmList({
    required this.alarms,
    required this.now,
    required this.onTap,
    required this.onToggle,
  });

  final List<Alarm> alarms;
  final DateTime now;
  final void Function(Alarm) onTap;
  final void Function(Alarm, bool) onToggle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (alarms.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('No alarms yet.')),
      );
    }
    return SliverList.builder(
      itemCount: alarms.length,
      itemBuilder: (context, i) {
        final a = alarms[i];
        final time = TimeOfDay(hour: a.hour, minute: a.minute).format(context);
        final details = [
          if (a.label.isNotEmpty) a.label,
          fmtDays(a.days),
          'Move ${fmtTotal(a.motion)}',
        ].join(' · ');
        final when = a.enabled && a.next != null
            ? 'Rings ${fmtDay(a.next!, now)} · in ${fmtUntil(a.next!, now)}'
            : 'Off';
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onTap(a),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedOpacity(
                      opacity: a.enabled ? 1 : 0.5,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            time,
                            style: text.headlineSmall?.copyWith(
                              fontFeatures: _tabular,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            details,
                            style: text.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            when,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Switch(value: a.enabled, onChanged: (on) => onToggle(a, on)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
