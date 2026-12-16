import 'dart:async';

import 'package:flutter/material.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/format.dart';
import '../app/settings.dart';
import '../app/theme/theme.dart';
import 'alarm_card.dart';
import 'dialogs.dart';
import 'settings_screen.dart';

const _tabular = [FontFeature.tabularFigures()];

/// The only main screen: ringing status (when ringing), alarm cards, and a
/// large + button. Settings sit behind the icon in the top right.
class AlarmsScreen extends StatefulWidget {
  const AlarmsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<AlarmsScreen> createState() => _AlarmsScreenState();
}

class _AlarmsScreenState extends State<AlarmsScreen>
    with WidgetsBindingObserver {
  List<Alarm> _alarms = [];
  int? _expanded;
  RingState? _ring;
  bool _volumeOff = false;
  DateTime _now = DateTime.now();
  final Map<String, String> _soundTitles = {};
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

  Future<void> _refresh() => _guard(() async {
    final list = await NativeAlarms.list();
    final volume = await NativeAlarms.alarmVolume();
    for (final uri in list.map((a) => a.ringtone).toSet()) {
      if (!_soundTitles.containsKey(uri)) {
        _soundTitles[uri] = await NativeAlarms.ringtoneTitle(uri);
      }
    }
    if (mounted) {
      setState(() {
        _alarms = list;
        _volumeOff = volume == 0;
      });
    }
  });

  void _announce(Alarm saved) {
    final next = saved.next;
    if (next == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Alarm set for ${fmtUntil(next, DateTime.now())} from now.',
          ),
        ),
      );
  }

  Future<void> _save(Alarm a) => _guard(() async {
    final before = _alarms.where((x) => x.id == a.id).firstOrNull;
    final saved = await NativeAlarms.save(a);
    await _refresh();
    // Announce when the ring time changed or the alarm was switched on.
    final timeChanged =
        before == null ||
        before.hour != a.hour ||
        before.minute != a.minute ||
        before.days != a.days ||
        !before.enabled;
    if (saved.enabled && timeChanged) _announce(saved);
  });

  Future<void> _create() async {
    final now = TimeOfDay.now();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (now.hour + 1) % 24, minute: 0),
    );
    if (t == null) return;
    await _guard(() async {
      final saved = await NativeAlarms.save(
        Alarm(hour: t.hour, minute: t.minute),
      );
      await _refresh();
      setState(() => _expanded = saved.id);
      _announce(saved);
    });
  }

  Future<void> _delete(Alarm a) async {
    final name = a.label.isEmpty
        ? TimeOfDay(hour: a.hour, minute: a.minute).format(context)
        : a.label;
    if (!await confirmDelete(context, '$name alarm')) return;
    await _guard(() => NativeAlarms.delete(a.id));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final ring = _ring;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Unsnooze Me'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(settings: widget.settings),
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: Neon.boxGlow(
            context,
            Theme.of(context).colorScheme.primary,
            strength: 0.8,
          ),
        ),
        child: FloatingActionButton.large(
          tooltip: 'Add alarm',
          shape: const CircleBorder(),
          onPressed: _create,
          child: const Icon(Icons.add),
        ),
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            if (ring != null && ring.active)
              SliverToBoxAdapter(child: _RingCard(ring)),
            if (_volumeOff) const SliverToBoxAdapter(child: _VolumeOffCard()),
            if (_alarms.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No alarms yet. Tap + to add one.')),
              ),
            SliverList.builder(
              itemCount: _alarms.length,
              itemBuilder: (context, i) {
                final a = _alarms[i];
                return AlarmCard(
                  key: ValueKey(a.id),
                  alarm: a,
                  now: _now,
                  expanded: _expanded == a.id,
                  soundTitle: _soundTitles[a.ringtone] ?? 'Default',
                  onExpand: () => setState(
                    () => _expanded = _expanded == a.id ? null : a.id,
                  ),
                  onChanged: _save,
                  onDelete: () => _delete(a),
                );
              },
            ),
            // Room for the large + button.
            const SliverToBoxAdapter(child: SizedBox(height: 136)),
          ],
        ),
      ),
    );
  }
}

/// Live status while an alarm rings, matching the notification:
/// "Name · 00:05:00", what to do, and a bar that fills as you move.
class _RingCard extends StatelessWidget {
  const _RingCard(this.r);

  final RingState r;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final name = r.label.isEmpty ? 'Alarm' : r.label;
    final neon = Neon.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: Neon.boxGlow(context, scheme.primary, strength: 0.7),
      ),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: neon
              ? BorderSide(color: scheme.primary, width: 1.5)
              : BorderSide.none,
        ),
        color: scheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$name · ${fmtLive(r.remaining)}',
                style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimaryContainer,
                  fontFeatures: _tabular,
                  shadows: Neon.textGlow(context, scheme.primary),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                r.moving
                    ? 'Stop and the alarm will ring again.'
                    : 'Move to silence the alarm.',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 12),
              Stack(
                children: [
                  // Neon: the filled part of the bar glows.
                  if (neon && r.fraction > 0)
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: r.fraction.clamp(0.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: Neon.boxGlowFor(
                              scheme.primary,
                              strength: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: r.fraction,
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VolumeOffCard extends StatelessWidget {
  const _VolumeOffCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(Icons.volume_off, color: scheme.onErrorContainer),
        title: Text(
          'Alarm volume is off',
          style: TextStyle(color: scheme.onErrorContainer),
        ),
        subtitle: Text(
          'Alarms will only vibrate. Turn up the alarm volume in your '
          'phone’s sound settings.',
          style: TextStyle(color: scheme.onErrorContainer),
        ),
      ),
    );
  }
}
