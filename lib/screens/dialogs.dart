import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pop-up for the movement duration: hours, minutes and seconds typed into
/// three boxes (as in AnkiGate). Hours go up to 23. Returns null when
/// cancelled; never returns zero.
Future<Duration?> showDurationDialog(BuildContext context, Duration initial) =>
    showDialog<Duration>(
      context: context,
      builder: (_) => _DurationDialog(initial: initial),
    );

class _DurationDialog extends StatefulWidget {
  const _DurationDialog({required this.initial});

  final Duration initial;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  late final _h = TextEditingController(
    text: '${widget.initial.inHours.clamp(0, 23)}',
  );
  late final _m = TextEditingController(
    text: '${widget.initial.inMinutes % 60}',
  );
  late final _s = TextEditingController(
    text: '${widget.initial.inSeconds % 60}',
  );

  @override
  void dispose() {
    _h.dispose();
    _m.dispose();
    _s.dispose();
    super.dispose();
  }

  int _read(TextEditingController c) => int.tryParse(c.text) ?? 0;

  Duration get _value =>
      Duration(hours: _read(_h), minutes: _read(_m), seconds: _read(_s));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = _value;
    return AlertDialog(
      title: const Text('Move for how long?'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _field(_h, 'h', 23, autofocus: true)),
                const SizedBox(width: 12),
                Expanded(child: _field(_m, 'm', 59)),
                const SizedBox(width: 12),
                Expanded(child: _field(_s, 's', 59)),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Total time the phone must be moving. Stopping pauses the '
              'countdown and the alarm rings again.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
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
    );
  }

  Widget _field(
    TextEditingController c,
    String unit,
    int max, {
    bool autofocus = false,
  }) {
    return TextField(
      controller: c,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, _MaxValue(max)],
      // Select everything on tap so typing replaces the number.
      onTap: () => c.selection = TextSelection(
        baseOffset: 0,
        extentOffset: c.text.length,
      ),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        suffixText: unit,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

/// Rejects edits that would go above [max].
class _MaxValue extends TextInputFormatter {
  const _MaxValue(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final v = int.tryParse(newValue.text);
    return v != null && v > max ? oldValue : newValue;
  }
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
