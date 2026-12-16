import 'package:alarm_app/app/settings.dart';
import 'package:alarm_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final alarms = [
    for (var i = 0; i < 4; i++)
      {
        'id': i + 1,
        'hour': 6 + i,
        'minute': 30,
        'days': i == 0 ? 0 : 0x1F,
        'enabled': i != 2,
        'label': i == 1 ? 'Work with a fairly long label' : '',
        'ringtone': '',
        'vibrate': true,
        'crescendo': false,
        'motionSeconds': 600,
        'nextMillis': i == 2
            ? null
            : DateTime.now().add(Duration(hours: i + 1)).millisecondsSinceEpoch,
      },
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('alarm_app/alarms'),
      (call) async => switch (call.method) {
        'list' => alarms,
        'alarmVolume' => 1.0,
        _ => null,
      },
    );
    messenger.setMockStreamHandler(
      const EventChannel('alarm_app/ring_state'),
      MockStreamHandler.inline(
        onListen: (_, sink) => sink.success({
          'active': true,
          'moving': false,
          'label': 'Work',
          'remainingMs': 300000,
          'targetMs': 600000,
        }),
      ),
    );
  });

  for (final size in [const Size(400, 860), const Size(900, 408)]) {
    testWidgets('no overflow at ${size.width}x${size.height}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final settings = await AppSettings.load();
      await tester.pumpWidget(AlarmApp(settings: settings));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('Work · Still · alarm ringing'), findsOneWidget);
      expect(find.byTooltip('Add alarm'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Expand the first card and check its rows fit.
      await tester.tap(find.byTooltip('Expand').first);
      await tester.pumpAndSettle();
      expect(find.text('Gradually increase volume'), findsOneWidget);
      expect(find.text('Move for 10m'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Dispose the 1 s clock.
      await tester.pumpWidget(const SizedBox());
    });
  }
}
