import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home.dart';
import 'screens/language.dart';
import 'screens/login.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: brand, statusBarIconBrightness: Brightness.light));
  await AppState.instance.init();
  runApp(const ClearKaratApp());
}

class ClearKaratApp extends StatelessWidget {
  const ClearKaratApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final state = AppState.instance;
        final Widget home = !state.langChosen
            ? const LanguageScreen(firstRun: true)
            : state.me == null
                ? const LoginScreen()
                : const HomeScreen();
        return MaterialApp(
          // Slightly larger text for workshop conditions
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.of(context).textScaler.clamp(minScaleFactor: 1.05)),
            child: child!,
          ),
          title: 'ClearKarat',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: home,
        );
      },
    );
  }
}
