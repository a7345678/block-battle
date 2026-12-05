import 'package:flutter/material.dart';

import 'game_icon.dart';

enum ControlGroup { all, movement, actions }

/// Movement and action buttons can sit on opposite sides of a board.
/// Each button listens for its own pointers so both players can act together.
class TouchControls extends StatelessWidget {
  const TouchControls({
    super.key,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    this.rotateLocked = false,
    this.group = ControlGroup.all,
    this.buttonSize = const Size.square(54),
    this.gap = 8,
    this.groupGap,
  });

  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final bool rotateLocked;
  final ControlGroup group;
  final Size buttonSize;
  final double gap;
  final double? groupGap;

  @override
  Widget build(BuildContext context) {
    final direction = group == ControlGroup.actions
        ? Axis.vertical
        : Axis.horizontal;
    final buttons = <Widget>[
      if (group != ControlGroup.actions)
        _PtrBtn(
          label: '左移',
          icon: GameSymbol.left,
          accent: accent,
          size: buttonSize,
          onPress: onLeft,
        ),
      if (group != ControlGroup.actions)
        _PtrBtn(
          label: '右移',
          icon: GameSymbol.right,
          accent: accent,
          size: buttonSize,
          onPress: onRight,
        ),
      if (group != ControlGroup.movement)
        _PtrBtn(
          label: '旋转',
          icon: GameSymbol.rotate,
          accent: rotateLocked ? Colors.white38 : accent,
          size: buttonSize,
          onPress: onRotate,
          disabled: rotateLocked,
        ),
      if (group != ControlGroup.movement)
        _PtrBtn(
          label: '软降',
          icon: GameSymbol.down,
          accent: accent,
          size: buttonSize,
          onPress: onSoft,
        ),
      if (group != ControlGroup.movement)
        _PtrBtn(
          label: '硬降',
          icon: GameSymbol.doubleDown,
          accent: accent,
          size: buttonSize,
          onPress: onHard,
        ),
    ];

    final spaced = <Widget>[];
    for (var i = 0; i < buttons.length; i++) {
      if (i > 0) {
        final spacing = group == ControlGroup.all && i == 2
            ? groupGap ?? gap
            : gap;
        spaced.add(
          direction == Axis.horizontal
              ? SizedBox(width: spacing)
              : SizedBox(height: spacing),
        );
      }
      spaced.add(buttons[i]);
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Flex(
        direction: direction,
        mainAxisSize: MainAxisSize.min,
        children: spaced,
      ),
    );
  }
}

class _PtrBtn extends StatefulWidget {
  const _PtrBtn({
    required this.icon,
    required this.label,
    required this.accent,
    required this.size,
    required this.onPress,
    this.disabled = false,
  });

  final GameSymbol icon;
  final String label;
  final Color accent;
  final Size size;
  final VoidCallback onPress;
  final bool disabled;

  @override
  State<_PtrBtn> createState() => _PtrBtnState();
}

class _PtrBtnState extends State<_PtrBtn> {
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointer != null;
    final disabled = widget.disabled;
    return Semantics(
      button: true,
      enabled: !disabled,
      onTap: disabled ? null : widget.onPress,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (disabled) return;
          if (_activePointer != null) return;
          _activePointer = event.pointer;
          setState(() {});
          widget.onPress();
        },
        onPointerUp: (event) {
          if (event.pointer == _activePointer) {
            _activePointer = null;
            setState(() {});
          }
        },
        onPointerCancel: (event) {
          if (event.pointer == _activePointer) {
            _activePointer = null;
            setState(() {});
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          width: widget.size.width,
          height: widget.size.height,
          decoration: BoxDecoration(
            color: Colors.white.withValues(
              alpha: disabled ? 0.04 : (pressed ? 0.22 : 0.08),
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.accent.withValues(
                alpha: disabled ? 0.25 : (pressed ? 0.95 : 0.55),
              ),
              width: 1.1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameIcon(
                    widget.icon,
                    size: 28,
                    color: Colors.white.withValues(alpha: disabled ? .28 : .92),
                  ),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
