import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/key_value_store.dart';
import 'data/register_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app storage, the register still opens and
  // still adds up - it just cannot be kept. The store reports that and every
  // screen carries the warning, rather than the app refusing to start.
  KeyValueStore storage;
  try {
    storage = PreferencesStore(await SharedPreferences.getInstance());
  } on Exception {
    storage = MemoryStore();
  }

  runApp(AirconSubsApp(store: RegisterStore(storage)));
}

class AirconSubsApp extends StatefulWidget {
  const AirconSubsApp({required this.store, super.key});

  final RegisterStore store;

  @override
  State<AirconSubsApp> createState() => _AirconSubsAppState();
}

class _AirconSubsAppState extends State<AirconSubsApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Aircon Cleaning Subscriptions',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
