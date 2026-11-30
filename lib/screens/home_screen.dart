import 'package:flutter/material.dart';

import '../app.dart';
import '../audio/game_sfx.dart';
import '../audio/word_tts.dart';
import 'battle_screen.dart';
import 'online_lobby_screen.dart';
import 'settings_screen.dart';
import 'word_practice_screen.dart';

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
                          '同屏对坐双人 · 或 WebRTC 联机 1v1 分享房间',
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
                          onPressed: () async {
                            await GameSfx.unlock();
                            if (!context.mounted) return;
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const BattleScreen(),
                              ),
                            );
                          },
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
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const OnlineLobbyScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            '联机对战',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(220, 48),
                          ),
                          onPressed: () async {
                            await WordTts.unlock();
                            if (!context.mounted) return;
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const WordPracticeScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            '练单词',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        _Hint(
                          title: '手机竖屏（对坐）',
                          color: cs.primary,
                          lines: const [
                            '上半屏：玩家 1（整区旋转 180°）+ 顶端触控',
                            '下半屏：玩家 2 + 底端触控',
                            '← → 旋 软降 硬降；点 HOLD 暂存；双手可同时按',
                          ],
                        ),
                        const SizedBox(height: 14),
                        _Hint(
                          title: '桌面 / Web 键盘（可选）',
                          color: const Color(0xFFF4A261),
                          lines: const [
                            'P1：A D · S · W · E · L',
                            'P2：← → · ↓ · ↑ · Right Shift · 3',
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

class _Hint extends StatelessWidget {
  const _Hint({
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
