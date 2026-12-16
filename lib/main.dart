import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'alarms/native_alarms.dart';
import 'app/settings.dart';
import 'app/theme/theme.dart';
import 'screens/alarms_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  runApp(UnsnoozeMeApp(settings: settings));
  if (await Permission.notification.isDenied) {
    await Permission.notification.request();
  }
}

class UnsnoozeMeApp extends StatelessWidget {
  const UnsnoozeMeApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final filter = styleFilter(settings.style);
        final theme = buildTheme(
          settings.appearance,
          settings.accent,
          style: settings.style,
        );
        // The ringing notification's bar follows the app's theme colour.
        NativeAlarms.setNotificationColor(theme.colorScheme.primary).ignore();
        return MaterialApp(
          title: 'Unsnooze Me',
          debugShowCheckedModeBanner: false,
          theme: theme,
          scrollBehavior: const MaterialScrollBehavior().copyWith(
            overscroll: false,
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          builder: filter == null
              ? null
              : (context, child) =>
                    ColorFiltered(colorFilter: filter, child: child),
          home: AlarmsScreen(settings: settings),
        );
      },
    );
  }
}
