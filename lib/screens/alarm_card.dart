import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/format.dart';
import '../app/theme/theme.dart';
import 'dialogs.dart';

const _tabular = [FontFeature.tabularFigures()];
const _anim = Duration(milliseconds: 200);

/// One alarm as an expandable card. Collapsed: time, day, switch.
/// Expanded: every setting is a row; tapping a row opens a pop-up.
/// Every change is saved straight away through [onChanged].
class AlarmCard extends StatelessWidget {
  const AlarmCard({
    super.key,
    required this.alarm,
    required this.now,
    required this.expanded,
    required this.soundTitle,
    required this.onExpand,
    required this.onChanged,
    required this.onDelete,
  });

  final Alarm alarm;
  final DateTime now;
  final bool expanded;
  final String soundTitle;
  final VoidCallback onExpand;
  final ValueChanged<Alarm> onChanged;
  final VoidCallback onDelete;

  String _dayText() {
    final next = alarm.next;
    if (alarm.days != 0) return fmtDays(alarm.days);
    if (next == null) return 'Not scheduled';
    return fmtDay(next, now);
  }

  Future<void> _pickTime(BuildContext context) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: alarm.hour, minute: alarm.minute),
    );
    if (t != null) {
      onChanged(alarm.copyWith(hour: t.hour, minute: t.minute, enabled: true));
    }
  }

  Future<void> _pickLabel(BuildContext context) async {
    final l = await showLabelDialog(context, alarm.label);
    if (l != null) onChanged(alarm.copyWith(label: l));
  }

  Future<void> _pickDuration(BuildContext context) async {
    final d = await showDurationDialog(context, alarm.motion);
    if (d != null) onChanged(alarm.copyWith(motion: d));
  }

  Future<void> _pickSound(BuildContext context) async {
    try {
      final picked = await NativeAlarms.pickRingtone(alarm.ringtone);
      if (picked != null) onChanged(alarm.copyWith(ringtone: picked.uri));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not complete that: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final on = alarm.enabled;

    final timeText = Text(
      TimeOfDay(hour: alarm.hour, minute: alarm.minute).format(context),
      // Big and light, like the stock Clock.
      style: text.displayLarge?.copyWith(
        fontWeight: FontWeight.w400,
        color: on ? scheme.onSurface : scheme.onSurfaceVariant,
        fontFeatures: _tabular,
        // Neon: switched-on times glow like a tube in the accent.
        shadows: on ? Neon.textGlow(context, scheme.primary) : null,
      ),
    );

    final chevron = IconButton(
      tooltip: expanded ? 'Collapse' : 'Expand',
      onPressed: onExpand,
      iconSize: 20,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHighest,
        foregroundColor: scheme.onSurfaceVariant,
        minimumSize: const Size(32, 32),
        fixedSize: const Size(32, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: AnimatedRotation(
        turns: expanded ? 0.5 : 0,
        duration: _anim,
        curve: Curves.easeOut,
        child: const Icon(Icons.expand_more),
      ),
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      color: expanded ? scheme.surfaceContainerHigh : scheme.surfaceContainer,
      child: InkWell(
        onTap: onExpand,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
          child: AnimatedSize(
            duration: _anim,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Label row (expanded) or label caption (collapsed) + chevron.
                // Collapsed without a label: no label line, so the card is
                // shorter and the chevron sits beside the time (as in Clock).
                if (!expanded && alarm.label.isEmpty)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: timeText),
                      chevron,
                    ],
                  )
                else ...[
                  // Label row (expanded) or label caption (collapsed).
                  Row(
                    children: [
                      Expanded(
                        child: expanded
                            ? _Row(
                                icon: Icons.label_outline,
                                title: alarm.label.isEmpty
                                    ? 'Add label'
                                    : alarm.label,
                                muted: alarm.label.isEmpty,
                                onTap: () => _pickLabel(context),
                              )
                            : Text(
                                alarm.label,
                                style: text.titleSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      chevron,
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: expanded
                        ? InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _pickTime(context),
                            child: timeText,
                          )
                        : timeText,
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          _dayText(),
                          if (!expanded) 'Move ${fmtTotal(alarm.motion)}',
                        ].join(' · '),
                        style: text.titleMedium?.copyWith(
                          color: on
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    _GlowSwitch(
                      glow: on && Neon.of(context),
                      child: Switch(
                        value: on,
                        onChanged: (v) => onChanged(alarm.copyWith(enabled: v)),
                      ),
                    ),
                  ],
                ),
                if (expanded) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 7; i++)
                          _DayOption(
                            letter: dayLetters[i],
                            name: dayShort[i],
                            selected: alarm.days & (1 << i) != 0,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onChanged(
                                alarm.copyWith(days: alarm.days ^ (1 << i)),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Row(
                    icon: Icons.directions_walk,
                    title: 'Move for ${fmtTotal(alarm.motion)}',
                    onTap: () => _pickDuration(context),
                  ),
                  _Row(
                    icon: Icons.notifications_active_outlined,
                    title: soundTitle,
                    onTap: () => _pickSound(context),
                  ),
                  _Row(
                    icon: Icons.vibration,
                    title: 'Vibrate',
                    onTap: () =>
                        onChanged(alarm.copyWith(vibrate: !alarm.vibrate)),
                    trailing: Checkbox(
                      shape: const CircleBorder(),
                      value: alarm.vibrate,
                      onChanged: (v) => onChanged(alarm.copyWith(vibrate: v)),
                    ),
                  ),
                  _Row(
                    icon: Icons.trending_up,
                    title: 'Gradually increase volume',
                    onTap: () =>
                        onChanged(alarm.copyWith(crescendo: !alarm.crescendo)),
                    trailing: Checkbox(
                      shape: const CircleBorder(),
                      value: alarm.crescendo,
                      onChanged: (v) => onChanged(alarm.copyWith(crescendo: v)),
                    ),
                  ),
                  _Row(
                    icon: Icons.delete_outline,
                    title: 'Delete',
                    onTap: onDelete,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A setting row inside an expanded card: icon, title, optional trailing.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
    this.muted = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              icon,
              color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Round weekday option: outlined when off, filled in the accent when on.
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
            duration: _anim,
            curve: Curves.easeOut,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? scheme.primary : null,
              boxShadow: selected
                  ? Neon.boxGlow(context, scheme.primary, strength: 0.6)
                  : null,
              border: Border.all(
                color: selected ? scheme.primary : scheme.outline,
                width: 1.5,
              ),
            ),
            child: Text(
              letter,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts a soft accent glow behind a switch's track (Neon only).
class _GlowSwitch extends StatelessWidget {
  const _GlowSwitch({required this.glow, required this.child});

  final bool glow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!glow) return child;
    final color = Theme.of(context).colorScheme.primary;
    return Stack(
      alignment: Alignment.center,
      children: [
        // The M3 switch track is 52 × 32.
        Container(
          width: 52,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: Neon.boxGlowFor(color, strength: 0.6),
          ),
        ),
        child,
      ],
    );
  }
}
