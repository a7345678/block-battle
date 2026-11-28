import 'package:flutter/material.dart';

import '../app.dart';
import 'battle_screen.dart';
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
            colors: [
              Color(0xFF0A0F1C),
              Color(0xFF12263A),
              Color(0xFF0D1B2A),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  tooltip: '设置',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.settings_outlined),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          TetrisBattleApp.displayName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineLarge
                              ?.copyWith(
                                fontSize: 44,
                                color: cs.primary,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '单机同屏双人对战 · 经典规则 · 消行攻击',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 16,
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
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const BattleScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            '开始对战',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        _ControlsHint(
                          title: '玩家 1',
                          color: const Color(0xFF2EC4B6),
                          lines: const [
                            'A / D 左右 · S 软降 · W 硬降',
                            'J / K 旋转 · L 暂存',
                          ],
                        ),
                        const SizedBox(height: 14),
                        _ControlsHint(
                          title: '玩家 2',
                          color: const Color(0xFFF4A261),
                          lines: const [
                            '← / → 左右 · ↓ 软降 · ↑ 硬降',
                            '数字 1 / 2 旋转 · 3 暂存',
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlsHint extends StatelessWidget {
  const _ControlsHint({
    required this.title,
    required this.color,
    required this.lines,
  });

  final String title;
  final Color color;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          for (final line in lines)
            Text(
              line,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 13,
                height: 1.35,
              ),
            ),
        ],
      ),
    );
  }
}
