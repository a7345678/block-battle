import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/game_sfx.dart';
import '../game/player_board.dart';
import '../game/solo_challenge.dart';
import '../widgets/game_icon.dart';
import '../widgets/player_battle_pane.dart';

class SoloChallengeScreen extends StatefulWidget {
  const SoloChallengeScreen({super.key});

  @override
  State<SoloChallengeScreen> createState() => _SoloChallengeScreenState();
}

class _SoloChallengeScreenState extends State<SoloChallengeScreen> {
  static const _accent = Color(0xFF62E8D9);
  static const _bestKey = 'solo.90s.highScore';
  static final _defenseButtonStyle = FilledButton.styleFrom(
    minimumSize: const Size(0, 48),
    visualDensity: VisualDensity.standard,
  );
  late final SoloChallenge _challenge;
  late final AppLifecycleListener _lifecycle;
  late final Future<SharedPreferences> _preferences;
  int _best = 0;

  @override
  void initState() {
    super.initState();
    _preferences = SharedPreferences.getInstance();
    _challenge = SoloChallenge(
      onFinished: (score) => unawaited(_readBest(score)),
    );
    _lifecycle = AppLifecycleListener(
      onInactive: _challenge.pause,
      onHide: _challenge.pause,
    );
    unawaited(_readBest());
  }

  Future<void> _readBest([int score = 0]) async {
    if (mounted && score > _best) setState(() => _best = score);
    try {
      final preferences = await _preferences;
      final stored = preferences.getInt(_bestKey) ?? 0;
      if (score > stored) await preferences.setInt(_bestKey, score);
      if (mounted && stored > _best) setState(() => _best = stored);
    } on Exception catch (error) {
      debugPrint('Could not store the challenge high score: $error');
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _challenge.dispose();
    super.dispose();
  }

  void _begin() {
    unawaited(GameSfx.unlock());
    _challenge.start();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.keyA:
        _challenge.left();
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.keyD:
        _challenge.right();
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.keyS:
        _challenge.soft();
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.keyW:
        _challenge.hard();
      case LogicalKeyboardKey.keyE:
        _challenge.rotate();
      case LogicalKeyboardKey.keyL:
        _challenge.hold();
      case LogicalKeyboardKey.digit1:
        _challenge.shield();
      case LogicalKeyboardKey.digit2:
        _challenge.thaw();
      case LogicalKeyboardKey.escape:
        if (event is KeyRepeatEvent) return KeyEventResult.handled;
        if (_challenge.phase == SoloPhase.playing) {
          _challenge.pause();
        } else if (_challenge.phase == SoloPhase.paused) {
          _challenge.resume();
        } else {
          Navigator.maybePop(context);
        }
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  int _ceilSeconds(Duration time) => (time.inMilliseconds + 999) ~/ 1000;

  String _clockText(Duration time) {
    final seconds = _ceilSeconds(time);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _challenge,
            builder: (context, _) {
              final board = _challenge.board;
              final playing = _challenge.phase == SoloPhase.playing;
              return Column(
                children: [
                  Row(
                    children: [
                      const GameBackButton(),
                      Expanded(
                        child: Text(
                          '90 秒挑战',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        _clockText(_challenge.remaining),
                        key: const ValueKey('solo-clock'),
                        style: Theme.of(
                          context,
                        ).textTheme.headlineSmall?.copyWith(color: _accent),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        onPressed: playing ? _challenge.pause : null,
                        tooltip: '暂停',
                        icon: const Icon(Icons.pause_rounded),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 5),
                    child: Wrap(
                      spacing: 15,
                      runSpacing: 4,
                      alignment: WrapAlignment.center,
                      children: [
                        Text('分数 ${board.score}'),
                        Text('最高 $_best'),
                        Text('速度 ${_challenge.level}'),
                        if (_challenge.nextFrost case final Duration time
                            when playing)
                          Text('霜冻 ${_ceilSeconds(time)} 秒'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AbsorbPointer(
                          absorbing: !playing,
                          child: PlayerBattlePane(
                            board: board,
                            accent: _accent,
                            expandPortraitBoard: true,
                            finished: _challenge.phase == SoloPhase.finished,
                            onLeft: _challenge.left,
                            onRight: _challenge.right,
                            onSoft: _challenge.soft,
                            onHard: _challenge.hard,
                            onRotate: _challenge.rotate,
                            onHold: _challenge.hold,
                          ),
                        ),
                        if (!playing) _panel(context),
                      ],
                    ),
                  ),
                  if (playing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonal(
                                  style: _defenseButtonStyle,
                                  onPressed: _challenge.canShield
                                      ? _challenge.shield
                                      : null,
                                  child: Text(
                                    board.shieldCharges > 0 ? '护盾已就绪' : '护盾',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.tonal(
                                  style: _defenseButtonStyle,
                                  onPressed: _challenge.canThaw
                                      ? _challenge.thaw
                                      : null,
                                  child: const Text('解冻'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '能量 ${board.energy}/${PlayerBoard.maxEnergy}',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final (title, details, action, callback) = switch (_challenge.phase) {
      SoloPhase.ready => (
        '单人挑战',
        '填平随机缺口，撑过 90 秒。每 10 秒加速，消行攒能量，用护盾挡霜冻或解冻棋格。',
        '开始挑战',
        _begin,
      ),
      SoloPhase.paused => ('暂停', '倒计时已暂停', '继续挑战', _challenge.resume),
      _ => (
        _challenge.survived ? '挑战完成' : '棋盘已满',
        '得分 ${_challenge.board.score} · 消除 ${_challenge.board.linesCleared} 行 · 最高 $_best',
        '再来一局',
        _begin,
      ),
    };
    return ColoredBox(
      color: const Color(0xCC070D16),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.headlineSmall?.copyWith(color: _accent),
                ),
                const SizedBox(height: 8),
                Text(details, textAlign: TextAlign.center),
                const SizedBox(height: 18),
                FilledButton(onPressed: callback, child: Text(action)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
