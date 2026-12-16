import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/settings.dart';
import '../app/theme/theme.dart';
import 'expandable_wrap.dart';

const appVersion = '0.4.0';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  Future<void> _test(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await NativeAlarms.test(
        const Alarm(hour: 0, minute: 0, motion: Duration(seconds: 30)),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Test alarm rings in 10 seconds.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not complete that: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            const SettingsHeading('Theme'),
            const SizedBox(height: 12),
            const SettingsSubheading('Appearance'),
            const SizedBox(height: 8),
            SegmentedButton<AppearanceMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: AppearanceMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: AppearanceMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
                ButtonSegment(
                  value: AppearanceMode.black,
                  icon: Icon(Icons.contrast),
                  label: Text('Black'),
                ),
              ],
              selected: {settings.appearance},
              onSelectionChanged: (s) => settings.appearance = s.first,
            ),
            const SizedBox(height: 16),
            const SettingsSubheading('Style'),
            const SizedBox(height: 8),
            SegmentedButton<AppStyle>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: AppStyle.flat,
                  icon: Icon(Icons.square_outlined),
                  label: Text('Flat'),
                ),
                ButtonSegment(
                  value: AppStyle.neon,
                  icon: Icon(Icons.auto_awesome_outlined),
                  label: Text('Neon'),
                ),
                ButtonSegment(
                  value: AppStyle.grayscale,
                  icon: Icon(Icons.gradient),
                  label: Text('Grayscale'),
                ),
              ],
              selected: {settings.style},
              onSelectionChanged: (s) {
                settings.style = s.first;
                NativeAlarms.setLauncherIcon(s.first.name).ignore();
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'The app icon follows the style. It changes after you leave '
                'the app.',
                style: muted,
              ),
            ),
            const SizedBox(height: 16),
            ExpandableWrap(
              label: 'Accent',
              // Same look as the Appearance and Style subheadings.
              labelStyle: theme.textTheme.titleSmall?.copyWith(
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              itemExtent: 56,
              selectedIndex: AccentPalette.values.indexOf(settings.accent),
              children: [
                for (final a in AccentPalette.values)
                  _AccentSwatch(
                    accent: a,
                    selected: a == settings.accent,
                    onTap: () {
                      if (a != settings.accent) {
                        HapticFeedback.selectionClick();
                      }
                      settings.accent = a;
                    },
                  ),
              ],
            ),
            if (settings.style.colourless)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Accent colors have no effect with Grayscale. Your choice '
                  'is kept for Flat and Neon.',
                  style: muted,
                ),
              ),
            const SizedBox(height: 24),
            const SettingsHeading('Alarms'),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.science_outlined),
              title: const Text('Test alarm'),
              subtitle: const Text(
                'Rings in 10 seconds and needs 30s of movement.',
              ),
              onTap: () => _test(context),
            ),
            const SizedBox(height: 32),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.info_outline),
              title: Text('Unsnooze Me'),
              subtitle: Text(
                'Version $appVersion\nAll data is stored only on this device.',
              ),
              isThreeLine: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// 48 px accent circle with its name underneath (as in Pomodice).
class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final AccentPalette accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = Color(accent.seed);
    return Semantics(
      button: true,
      selected: selected,
      label: '${accent.label} accent',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 56,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: theme.colorScheme.onSurface, width: 3)
                      : null,
                ),
                child: selected ? Icon(Icons.check, color: onColor(c)) : null,
              ),
              const SizedBox(height: 4),
              Text(
                accent.label,
                style: theme.textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
