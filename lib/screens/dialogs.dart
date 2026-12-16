import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Pop-up for the movement duration: hours, minutes and seconds wheels.
/// Returns null when cancelled; never returns zero.
Future<Duration?> showDurationDialog(BuildContext context, Duration initial) {
  var value = initial;
  return showDialog<Duration>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Move for how long?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 200,
              width: 320,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: Theme.of(context).brightness,
                ),
                child: CupertinoTimerPicker(
                  mode: CupertinoTimerPickerMode.hms,
                  initialTimerDuration: initial,
                  onTimerDurationChanged: (d) => setState(() => value = d),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Total time the phone must be moving. Stopping pauses the '
              'countdown and the alarm rings again.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: value == Duration.zero
                ? null
                : () => Navigator.pop(context, value),
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
}

/// Pop-up for the alarm label. Returns null when cancelled.
Future<String?> showLabelDialog(BuildContext context, String initial) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Label'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          hintText: 'e.g. Work',
        ),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

/// "Delete alarm?" confirmation.
Future<bool> confirmDelete(BuildContext context, String name) async {
  final scheme = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text('Delete $name?'),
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
  return ok ?? false;
}
