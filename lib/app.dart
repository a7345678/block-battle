import 'package:flutter/material.dart';

import 'online/deep_link.dart';
import 'screens/home_screen.dart';
import 'screens/online_entry.dart';

class TetrisBattleApp extends StatelessWidget {
  const TetrisBattleApp({super.key, this.initialRoomCode});

  static const String displayName = '方块对战';
  static const String bundleId = 'com.a7345678.tetrisbattle';

  /// Same-origin privacy page when running as web; otherwise in-app path label.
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
    return 'app://privacy';
  }

  /// From `?room=` / `#/r/` when the web share link is opened.
  final String? initialRoomCode;

  @override
  Widget build(BuildContext context) {
    final room = initialRoomCode ?? roomCodeFromUri(Uri.base);
    final baseText = ThemeData(brightness: Brightness.dark).textTheme;
    return MaterialApp(
      title: displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        fontFamily: 'AppSans',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2EC4B6),
          brightness: Brightness.dark,
          surface: const Color(0xFF0F172A),
        ),
        scaffoldBackgroundColor: const Color(0xFF0A0F1C),
        textTheme: baseText.apply(fontFamily: 'AppSans').copyWith(
              headlineLarge: baseText.headlineLarge?.copyWith(
                fontFamily: 'AppSans',
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
      ),
      home: room != null
          ? DeferredOnlineLobby(initialRoomCode: room)
          : const HomeScreen(),
    );
  }
}
