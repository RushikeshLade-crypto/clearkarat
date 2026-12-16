import 'package:flutter/material.dart';

import 'screens/home.dart';
import 'screens/login.dart';
import 'state.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.init();
  runApp(const ClearKaratApp());
}

class ClearKaratApp extends StatelessWidget {
  const ClearKaratApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => MaterialApp(
        // Slightly larger text for workshop conditions
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.of(context).textScaler.clamp(minScaleFactor: 1.08)),
          child: child!,
        ),
        title: 'ClearKarat',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: gold, surface: const Color(0xFFFBF8F2)),
          scaffoldBackgroundColor: const Color(0xFFF6F3EC),
          useMaterial3: true,
          cardTheme: const CardThemeData(color: Colors.white, elevation: 0.5),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(backgroundColor: gold, minimumSize: const Size(64, 52), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ),
        home: AppState.instance.me == null ? const LoginScreen() : const HomeScreen(),
      ),
    );
  }
}
