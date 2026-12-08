import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'online/deep_link.dart';
import 'screens/frost_challenge_screen.dart';
import 'screens/frost_duel_screen.dart';
import 'screens/frost_levels_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/online_lobby_screen.dart';

class BlockBattleApp extends StatelessWidget {
  const BlockBattleApp({super.key, this.initialRoomCode});

  static const String displayName = '方块对战';
  static const String bundleId = 'com.a7345678.blockbattle';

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
        '/ice-levels': (_) => const FrostLevelsScreen(),
        '/ice': (_) => const FrostChallengeScreen(),
        '/solo': (_) => const FrostChallengeScreen(),
        '/local': (_) => const FrostDuelScreen(),
        '/computer': (_) => const FrostDuelScreen(computer: true),
        '/online': (_) => const OnlineLobbyScreen(),
        '/settings': (_) => const SettingsScreen(),
      },
      home: room != null
          ? OnlineLobbyScreen(initialRoomCode: room)
          : const HomeScreen(),
    );
  }
}
