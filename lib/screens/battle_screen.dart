import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../widgets/game_icon.dart';
import '../widgets/player_battle_pane.dart';

/// Two players face each other in portrait and sit side by side in landscape.
class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

enum _BattleLayout {
  automatic('自动'),
  portrait('竖屏对坐'),
  landscape('横屏并排');

  const _BattleLayout(this.label);

  final String label;
}

class _BattleScreenState extends State<BattleScreen> {
  late final BattleController _battle;
  final FocusNode _focus = FocusNode();
  var _layout = _BattleLayout.automatic;

  static const _p1Accent = Color(0xFF2EC4B6);
  static const _p2Accent = Color(0xFFF4A261);

  @override
  void initState() {
    super.initState();
    _battle = BattleController()..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _battle.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.keyA) {
      _battle.p1Left();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD) {
      _battle.p1Right();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS) {
      _battle.p1Soft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW) {
      _battle.p1Hard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyE) {
      _battle.p1RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL) {
      _battle.p1Hold();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _battle.p1UseItem(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _battle.p1UseItem(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.keyR) {
      if (event is KeyDownEvent) {
        _battle.p1Power(key == LogicalKeyboardKey.keyR);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      _battle.p2Left();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _battle.p2Right();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _battle.p2Soft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _battle.p2Hard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.shiftRight) {
      _battle.p2RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      _battle.p2Hold();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      _battle.p2UseItem(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      _battle.p2UseItem(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.digit5) {
      if (event is KeyDownEvent) {
        _battle.p2Power(key == LogicalKeyboardKey.digit5);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_battle.phase == BattlePhase.finished) {
        _battle.rematch();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Container(
          color: const Color(0xFF05070D),
          // Minimal inset — keep notch/home clear but maximize boards.
          child: SafeArea(
            minimum: const EdgeInsets.all(2),
            child: ListenableBuilder(
              listenable: _battle,
              builder: (context, _) {
                return Stack(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final landscape = switch (_layout) {
                          _BattleLayout.automatic =>
                            constraints.maxWidth > constraints.maxHeight,
                          _BattleLayout.portrait => false,
                          _BattleLayout.landscape => true,
                        };
                        final layoutMenu = _LayoutMenu(
                          layout: _layout,
                          onSelected: (layout) {
                            setState(() => _layout = layout);
                            _focus.requestFocus();
                          },
                        );
                        if (landscape) {
                          return _LandscapeSideBySide(
                            battle: _battle,
                            p1Accent: _p1Accent,
                            p2Accent: _p2Accent,
                            layoutMenu: layoutMenu,
                          );
                        }
                        return _PortraitOppositeEnds(
                          battle: _battle,
                          p1Accent: _p1Accent,
                          p2Accent: _p2Accent,
                          layoutMenu: layoutMenu,
                        );
                      },
                    ),
                    if (_battle.phase == BattlePhase.finished)
                      _ResultOverlay(
                        winnerName: _battle.winnerName ?? '',
                        p1Score: _battle.p1.score,
                        p2Score: _battle.p2.score,
                        p1Attack: _battle.p1.attackSent,
                        p2Attack: _battle.p2.attackSent,
                        onRematch: () {
                          _battle.rematch();
                          _focus.requestFocus();
                        },
                        onHome: () => Navigator.of(context).pop(),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Rotate the upper playfield so both players face their controls.
class _PortraitOppositeEnds extends StatelessWidget {
  const _PortraitOppositeEnds({
    required this.battle,
    required this.p1Accent,
    required this.p2Accent,
    required this.layoutMenu,
  });

  final BattleController battle;
  final Color p1Accent;
  final Color p2Accent;
  final Widget layoutMenu;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: RotatedBox(
            quarterTurns: 2,
            child: PlayerBattlePane(
              board: battle.p1,
              accent: p1Accent,
              finished: battle.phase == BattlePhase.finished,
              onLeft: battle.p1Left,
              onRight: battle.p1Right,
              onSoft: battle.p1Soft,
              onHard: battle.p1Hard,
              onRotate: battle.p1RotateCw,
              onHold: battle.p1Hold,
              onUseItem: battle.p1UseItem,
              onPower: battle.p1Power,
            ),
          ),
        ),
        _CenterStatusBar(battle: battle, layoutMenu: layoutMenu),
        Expanded(
          child: PlayerBattlePane(
            board: battle.p2,
            accent: p2Accent,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p2Left,
            onRight: battle.p2Right,
            onSoft: battle.p2Soft,
            onHard: battle.p2Hard,
            onRotate: battle.p2RotateCw,
            onHold: battle.p2Hold,
            onUseItem: battle.p2UseItem,
            onPower: battle.p2Power,
          ),
        ),
      ],
    );
  }
}

class _CenterStatusBar extends StatelessWidget {
  const _CenterStatusBar({required this.battle, required this.layoutMenu});

  final BattleController battle;
  final Widget layoutMenu;

  @override
  Widget build(BuildContext context) {
    final g1 = battle.p1.energy;
    final g2 = battle.p2.energy;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1220),
        border: Border.symmetric(
          horizontal: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          Text(
            battle.phase == BattlePhase.playing ? '对战' : '结束',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          _MiniIconBtn(
            icon: GameSymbol.close,
            tooltip: '返回',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _MiniTextBtn(label: '重开', onTap: battle.rematch),
          layoutMenu,
          const Spacer(),
          _GarbagePips(count: g1, color: const Color(0xFF2EC4B6), label: '1'),
          const SizedBox(width: 4),
          _GarbagePips(count: g2, color: const Color(0xFFF4A261), label: '2'),
          const Spacer(),
          Text(
            '${battle.p1.score}/${battle.p2.score}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutMenu extends StatelessWidget {
  const _LayoutMenu({required this.layout, required this.onSelected});

  final _BattleLayout layout;
  final ValueChanged<_BattleLayout> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 28,
      child: PopupMenuButton<_BattleLayout>(
        tooltip: '切换布局',
        initialValue: layout,
        onSelected: onSelected,
        padding: EdgeInsets.zero,
        icon: const GameIcon(GameSymbol.layout, size: 18),
        itemBuilder: (context) => [
          for (final option in _BattleLayout.values)
            PopupMenuItem(
              value: option,
              child: Semantics(
                selected: option == layout,
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      child: option == layout
                          ? const GameIcon(GameSymbol.check, size: 16)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text(option.label),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({required this.icon, required this.onTap, this.tooltip});

  final GameSymbol icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final child = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: SizedBox(
        width: 24,
        height: 24,
        child: GameIcon(
          icon,
          size: 14,
          color: Colors.white.withValues(alpha: 0.5),
        ),
      ),
    );
    if (tooltip == null) return child;
    return Tooltip(message: tooltip!, child: child);
  }
}

class _MiniTextBtn extends StatelessWidget {
  const _MiniTextBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withValues(alpha: 0.7),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _GarbagePips extends StatelessWidget {
  const _GarbagePips({
    required this.count,
    required this.color,
    required this.label,
  });

  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(0, 6);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 8, color: color.withValues(alpha: 0.85)),
        ),
        const SizedBox(width: 2),
        ...List.generate(3, (i) {
          final on = i < shown;
          return Container(
            width: 5,
            height: 8,
            margin: const EdgeInsets.only(left: 1),
            decoration: BoxDecoration(
              color: on
                  ? const Color(0xFFE63946)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(1),
            ),
          );
        }),
        const SizedBox(width: 2),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: count > 0 ? const Color(0xFFE63946) : Colors.white38,
          ),
        ),
      ],
    );
  }
}

/// Keep both playfields beside the centre status rail.
class _LandscapeSideBySide extends StatelessWidget {
  const _LandscapeSideBySide({
    required this.battle,
    required this.p1Accent,
    required this.p2Accent,
    required this.layoutMenu,
  });

  final BattleController battle;
  final Color p1Accent;
  final Color p2Accent;
  final Widget layoutMenu;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: PlayerBattlePane(
            alignment: Alignment.centerRight,
            board: battle.p1,
            accent: p1Accent,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p1Left,
            onRight: battle.p1Right,
            onSoft: battle.p1Soft,
            onHard: battle.p1Hard,
            onRotate: battle.p1RotateCw,
            onHold: battle.p1Hold,
            onUseItem: battle.p1UseItem,
            onPower: battle.p1Power,
          ),
        ),
        _LandscapeStatusRail(battle: battle, layoutMenu: layoutMenu),
        Expanded(
          child: PlayerBattlePane(
            alignment: Alignment.centerLeft,
            board: battle.p2,
            accent: p2Accent,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p2Left,
            onRight: battle.p2Right,
            onSoft: battle.p2Soft,
            onHard: battle.p2Hard,
            onRotate: battle.p2RotateCw,
            onHold: battle.p2Hold,
            onUseItem: battle.p2UseItem,
            onPower: battle.p2Power,
          ),
        ),
      ],
    );
  }
}

class _LandscapeStatusRail extends StatelessWidget {
  const _LandscapeStatusRail({required this.battle, required this.layoutMenu});

  final BattleController battle;
  final Widget layoutMenu;

  @override
  Widget build(BuildContext context) {
    final g1 = battle.p1.energy;
    final g2 = battle.p2.energy;
    return Container(
      width: 36,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1220),
        border: Border.symmetric(
          vertical: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          Text(
            battle.phase == BattlePhase.playing ? '对战' : '结束',
            style: TextStyle(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          _MiniIconBtn(
            icon: GameSymbol.close,
            tooltip: '返回',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _MiniTextBtn(label: '重开', onTap: battle.rematch),
          layoutMenu,
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  _RailGarbage(
                    count: g1,
                    color: const Color(0xFF2EC4B6),
                    label: '1',
                  ),
                  const SizedBox(height: 8),
                  _RailGarbage(
                    count: g2,
                    color: const Color(0xFFF4A261),
                    label: '2',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailGarbage extends StatelessWidget {
  const _RailGarbage({
    required this.count,
    required this.color,
    required this.label,
  });

  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(0, 4);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 8, color: color.withValues(alpha: 0.9)),
        ),
        const SizedBox(height: 2),
        ...List.generate(4, (i) {
          final on = i < shown;
          return Container(
            width: 10,
            height: 5,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: on
                  ? const Color(0xFFE63946)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(1),
            ),
          );
        }),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: count > 0 ? const Color(0xFFE63946) : Colors.white38,
          ),
        ),
      ],
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.winnerName,
    required this.p1Score,
    required this.p2Score,
    required this.p1Attack,
    required this.p2Attack,
    required this.onRematch,
    required this.onHome,
  });

  final String winnerName;
  final int p1Score;
  final int p2Score;
  final int p1Attack;
  final int p2Attack;
  final VoidCallback onRematch;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final isDraw = winnerName == '平局';
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            color: const Color(0xFF152033),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isDraw ? '平局' : '胜者',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isDraw ? '总分相同' : winnerName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2EC4B6),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '分数  $p1Score  :  $p2Score',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '垃圾  $p1Attack  :  $p2Attack',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(onPressed: onRematch, child: const Text('再来一局')),
                  const SizedBox(height: 8),
                  TextButton(onPressed: onHome, child: const Text('返回首页')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
