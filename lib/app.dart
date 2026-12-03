import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'online/deep_link.dart';
import 'screens/battle_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/online_lobby_screen.dart';

class TetrisBattleApp extends StatelessWidget {
  const TetrisBattleApp({super.key, this.initialRoomCode});

  static const String displayName = '方块对战';
  static String get bundleId =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? 'com.a7345678.blockbattle'
      : 'com.a7345678.tetrisbattle';

  /// Same-origin privacy page on web and the published policy on native.
  static String get privacyPolicyUrl {
    final base = Uri.base;
    if (base.hasScheme &&
        (base.scheme == 'http' || base.scheme == 'https') &&
        base.host.isNotEmpty) {
      final dir = base.path.endsWith('/')
          ? base.path
          : base.path.substring(0, base.path.lastIndexOf('/') + 1);
      final privacyPath = dir.endsWith('/')
          ? '${dir}privacy.html'
          : '$dir/privacy.html';
      return Uri(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: privacyPath,
      ).toString();
    }
    return '${publicGameUrl}privacy.html';
  }

  /// From `?room=` / `#/r/` when the web share link is opened.
  final String? initialRoomCode;

  @override
  Widget build(BuildContext context) {
    final room = initialRoomCode ?? roomCodeFromUri(Uri.base);
    return MaterialApp(
      title: displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        fontFamily: kIsWeb ? 'GameSans' : null,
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
      routes: {
        '/local': (_) => const BattleScreen(),
        '/online': (_) => const OnlineLobbyScreen(),
        '/settings': (_) => const SettingsScreen(),
      },
      home: room != null
          ? OnlineLobbyScreen(initialRoomCode: room)
          : const HomeScreen(),
    );
  }
}
