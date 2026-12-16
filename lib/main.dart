import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/material.dart';

import 'alarm_service.dart';
import 'screens/home_screen.dart';
import 'screens/ring_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Alarm.init();
  runApp(const AlarmApp());
}

final navigatorKey = GlobalKey<NavigatorState>();

class AlarmApp extends StatefulWidget {
  const AlarmApp({super.key});

  @override
  State<AlarmApp> createState() => _AlarmAppState();
}

class _AlarmAppState extends State<AlarmApp> {
  StreamSubscription<AlarmSet>? _ringSub;
  int? _showingId;

  @override
  void initState() {
    super.initState();
    AlarmService.requestPermissions();
    _ringSub = Alarm.ringing.listen(_onRinging);
  }

  Future<void> _onRinging(AlarmSet set) async {
    if (set.alarms.isEmpty || _showingId != null) return;
    final alarm = set.alarms.first;
    _showingId = alarm.id;
    // Wait for the navigator if the app was cold-started by the alarm.
    while (navigatorKey.currentState == null) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => RingScreen(alarm: alarm)),
    );
    _showingId = null;
  }

  @override
  void dispose() {
    _ringSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AlarmApp',
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.deepOrange,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
