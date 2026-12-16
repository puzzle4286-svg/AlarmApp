import 'package:flutter/material.dart';

import '../alarms/alarm.dart';
import '../alarms/native_alarms.dart';
import '../app/settings.dart';
import '../app/theme/theme.dart';

const appVersion = '0.3.0';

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
                ButtonSegment(value: AppStyle.flat, label: Text('Flat')),
                ButtonSegment(value: AppStyle.neon, label: Text('Neon')),
                ButtonSegment(
                  value: AppStyle.grayscale,
                  label: Text('Grayscale'),
                ),
              ],
              selected: {settings.style},
              onSelectionChanged: (s) {
                settings.style = s.first;
                NativeAlarms.setLauncherIcon(s.first.name).ignore();
              },
            ),
            const SizedBox(height: 16),
            _AccentChooser(settings: settings),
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
              title: Text('AlarmApp'),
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

/// Collapsible chooser of accent swatches (UI guide §7): closed shows one
/// row containing the selected accent; tapping the label opens all.
class _AccentChooser extends StatefulWidget {
  const _AccentChooser({required this.settings});

  final AppSettings settings;

  @override
  State<_AccentChooser> createState() => _AccentChooserState();
}

class _AccentChooserState extends State<_AccentChooser> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return LayoutBuilder(
      builder: (context, box) {
        const itemWidth = 64.0; // 48 swatch + spacing
        final perRow = (box.maxWidth / itemWidth).floor().clamp(
          1,
          AccentPalette.values.length,
        );
        var shown = AccentPalette.values.toList();
        if (!_open) {
          shown = shown.take(perRow).toList();
          if (!shown.contains(s.accent)) shown[perRow - 1] = s.accent;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              expanded: _open,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const SettingsSubheading('Accent'),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _open ? 0.25 : 0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        child: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (s.style.colourless)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Accent colors have no effect with Grayscale. Your choice '
                  'is kept for Flat and Neon.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topLeft,
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  for (final a in shown)
                    _Swatch(
                      accent: a,
                      selected: a == s.accent,
                      onTap: () => s.accent = a,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final AccentPalette accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(accent.seed);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: accent.label,
      excludeSemantics: true,
      child: Tooltip(
        message: accent.label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: selected
                        ? Border.all(color: scheme.onSurface, width: 3)
                        : null,
                  ),
                  child: selected
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  accent.label,
                  style: Theme.of(context).textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
