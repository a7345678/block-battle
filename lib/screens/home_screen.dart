import 'package:flutter/material.dart';

import '../widgets/game_icon.dart';

import '../app.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A0F1C), Color(0xFF12263A), Color(0xFF0D1B2A)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 52,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          BlockBattleApp.displayName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineLarge
                              ?.copyWith(fontSize: 44, color: cs.primary),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 54),
                            backgroundColor: const Color(0xFFBCEAFF),
                            foregroundColor: const Color(0xFF0B1321),
                          ),
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/ice-levels'),
                          child: const Text('冰格关卡'),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 54),
                            backgroundColor: const Color(0xFF294763),
                            foregroundColor: const Color(0xFFDCF3FF),
                          ),
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/ice'),
                          child: const Text('冰格挑战'),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '双人对战支持竖屏对坐和横屏并列',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 36),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 52),
                            backgroundColor: cs.primary,
                            foregroundColor: const Color(0xFF06201C),
                          ),
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/local'),
                          child: const Text(
                            '同屏对战',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 48),
                          ),
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/computer'),
                          child: const Text('人机对战'),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(220, 48),
                          ),
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/online'),
                          child: const Text(
                            '联机对战',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text('竖屏（对坐） · 横屏（并列）'),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  tooltip: '设置',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    );
                  },
                  icon: const GameIcon(GameSymbol.settings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
