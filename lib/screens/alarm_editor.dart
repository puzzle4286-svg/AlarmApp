import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/format.dart';

sealed class EditorResult {}

class EditorSave extends EditorResult {
  EditorSave(this.alarm);
  final Alarm alarm;
}

class EditorDelete extends EditorResult {
  EditorDelete(this.id);
  final int id;
}

const motionOptions = [
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 2),
  Duration(minutes: 5),
  Duration(minutes: 10),
];

/// Bottom-sheet editor for a new ([existing] null) or existing alarm.
/// Returns null when dismissed.
Future<EditorResult?> showAlarmEditor(BuildContext context, Alarm? existing) {
  final now = TimeOfDay.now();
  final draft =
      existing ??
      Alarm(hour: (now.hour + 1) % 24, minute: 0, motion: motionOptions[1]);
  return showModalBottomSheet<EditorResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AlarmEditor(draft: draft, isNew: existing == null),
  );
}

class _AlarmEditor extends StatefulWidget {
  const _AlarmEditor({required this.draft, required this.isNew});

  final Alarm draft;
  final bool isNew;

  @override
  State<_AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<_AlarmEditor> {
  late Alarm _a = widget.draft;
  late final _label = TextEditingController(text: widget.draft.label);
  String _soundTitle = '…';

  @override
  void initState() {
    super.initState();
    NativeAlarms.ringtoneTitle(_a.ringtone)
        .then((t) => mounted ? setState(() => _soundTitle = t) : null)
        .catchError((_) => mounted ? setState(() => _soundTitle = '') : null);
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _a.hour, minute: _a.minute),
    );
    if (t != null) {
      setState(() => _a = _a.copyWith(hour: t.hour, minute: t.minute));
    }
  }

  Future<void> _pickSound() async {
    try {
      final picked = await NativeAlarms.pickRingtone(_a.ringtone);
      if (picked != null) {
        setState(() {
          _a = _a.copyWith(ringtone: picked.uri);
          _soundTitle = picked.title;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not complete that: $e')));
      }
    }
  }

  Future<void> _delete() async {
    final scheme = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Delete alarm?'),
        content: const Text('The alarm and its settings are removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, EditorDelete(_a.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final mq = MediaQuery.of(context);
    final time = TimeOfDay(hour: _a.hour, minute: _a.minute).format(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        math.max(mq.viewInsets.bottom, mq.viewPadding.bottom) + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.isNew ? 'New alarm' : 'Edit alarm',
              style: text.titleLarge,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _pickTime,
                child: Text(
                  time,
                  style: text.displayMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: scheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _label,
              maxLength: 30,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Label (optional)',
                hintText: 'e.g. Work',
              ),
            ),
            const SizedBox(height: 8),
            Text('Repeat', style: text.labelLarge),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 7; i++)
                  _DayOption(
                    letter: dayLetters[i],
                    name: dayShort[i],
                    selected: _a.days & (1 << i) != 0,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(
                        () => _a = _a.copyWith(days: _a.days ^ (1 << i)),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              fmtDays(_a.days),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Text('Move for', style: text.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<Duration>(
              showSelectedIcon: false,
              segments: [
                for (final d in motionOptions)
                  ButtonSegment(value: d, label: Text(fmtTotal(d))),
              ],
              selected: {
                motionOptions.contains(_a.motion)
                    ? _a.motion
                    : motionOptions[1],
              },
              onSelectionChanged: (s) =>
                  setState(() => _a = _a.copyWith(motion: s.first)),
            ),
            const SizedBox(height: 4),
            Text(
              'Total time the phone must be moving. Stopping pauses the '
              'countdown and the alarm rings again.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.music_note_outlined),
              title: const Text('Sound'),
              subtitle: Text(_soundTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickSound,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.vibration),
              title: const Text('Vibrate'),
              value: _a.vibrate,
              onChanged: (v) => setState(() => _a = _a.copyWith(vibrate: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.trending_up),
              title: const Text('Gradually increase volume'),
              subtitle: const Text('Over 30 seconds'),
              value: _a.crescendo,
              onChanged: (v) => setState(() => _a = _a.copyWith(crescendo: v)),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                EditorSave(
                  _a.copyWith(label: _label.text.trim(), enabled: true),
                ),
              ),
              child: const Text('Save'),
            ),
            if (!widget.isNew) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete alarm'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Round day option: filled in the accent when selected.
class _DayOption extends StatelessWidget {
  const _DayOption({
    required this.letter,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String letter, name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? scheme.primary : scheme.surfaceContainerHighest,
            ),
            child: Text(
              letter,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
