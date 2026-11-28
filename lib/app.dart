import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

class TetrisBattleApp extends StatelessWidget {
  const TetrisBattleApp({super.key});

  static const String displayName = '方块对战';
  static const String bundleId = 'com.a7345678.tetrisbattle';
  static const String privacyPolicyUrl =
      'https://example.com/tetrisbattle/privacy';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2EC4B6),
          brightness: Brightness.dark,
          surface: const Color(0xFF0F172A),
        ),
        scaffoldBackgroundColor: const Color(0xFF0A0F1C),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
