import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/frost_levels.dart';
import '../widgets/game_icon.dart';
import 'frost_challenge_screen.dart';

class FrostLevelsScreen extends StatefulWidget {
  const FrostLevelsScreen({super.key});

  @override
  State<FrostLevelsScreen> createState() => _FrostLevelsScreenState();
}

class _FrostLevelsScreenState extends State<FrostLevelsScreen> {
  static const _progressKey = 'solo.frost.completedLevels';
  int? _completed;
  bool _saveFailed = false;
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    unawaited(_loadProgress());
  }

  Future<void> _loadProgress() async {
    var completed = 0;
    try {
      final preferences = await SharedPreferences.getInstance();
      completed = (preferences.getInt(_progressKey) ?? 0).clamp(
        0,
        frostLevels.length,
      );
    } on Exception catch (error) {
      debugPrint('Could not read frost level progress: $error');
    }
    if (mounted) setState(() => _completed = completed);
  }

  void _markCompleted(FrostLevel level) {
    final completed = _completed ?? 0;
    if (level.number <= completed && !_saveFailed) return;
    final progress = level.number > completed ? level.number : completed;
    setState(() => _completed = progress);
    _saving = _saving.then((_) => _saveProgress(progress));
  }

  Future<void> _saveProgress(int completed) async {
    var saved = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getInt(_progressKey) ?? 0;
      saved =
          completed <= stored ||
          await preferences.setInt(_progressKey, completed);
    } on Exception catch (error) {
      debugPrint('Could not store frost level progress: $error');
    }
    if (mounted && _saveFailed == saved) setState(() => _saveFailed = !saved);
  }

  void _open(FrostLevel level) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FrostChallengeScreen(level: level, onLevelWon: _markCompleted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final completed = _completed;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const GameBackButton(),
        title: const Text('冰格关卡'),
      ),
      body: SafeArea(
        top: false,
        child: completed == null
            ? const Center(child: CircularProgressIndicator())
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 510),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    children: [
                      Text(
                        '已完成 $completed/${frostLevels.length} 关',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (_saveFailed) const Text('进度暂时无法保存'),
                      const SizedBox(height: 12),
                      for (final level in frostLevels) ...[
                        OutlinedButton(
                          onPressed: level.number <= completed + 1
                              ? () => _open(level)
                              : null,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 60),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            backgroundColor: level.number == completed + 1
                                ? const Color(0xFF203954)
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(child: Text(level.title)),
                              if (level.number <= completed)
                                const GameIcon(GameSymbol.check, size: 20)
                              else if (level.number > completed + 1)
                                const GameIcon(GameSymbol.lock, size: 20)
                              else
                                const GameIcon(GameSymbol.right, size: 20),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
