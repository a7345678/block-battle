import 'package:flutter/material.dart';

/// Single-row edge pad matching the mobile prototype:
/// ←  →  旋  软降  硬降
///
/// Uses [Listener] pointer-down (not GestureArena) so both players can press
/// at the same time.
class TouchControls extends StatelessWidget {
  const TouchControls({
    super.key,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    this.compact = false,
  });

  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Dense pads free vertical space for equal boards on phone.
    final gap = compact ? 3.0 : 8.0;
    final size = compact ? 36.0 : 54.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 1 : 0),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PtrBtn(
              icon: Icons.chevron_left,
              accent: accent,
              size: size,
              onPress: onLeft,
            ),
            SizedBox(width: gap),
            _PtrBtn(
              icon: Icons.chevron_right,
              accent: accent,
              size: size,
              onPress: onRight,
            ),
            SizedBox(width: gap),
            _PtrBtn(
              icon: Icons.rotate_right,
              accent: accent,
              size: size,
              onPress: onRotate,
            ),
            SizedBox(width: gap),
            _PtrBtn(
              icon: Icons.keyboard_arrow_down,
              accent: accent,
              size: size,
              onPress: onSoft,
            ),
            SizedBox(width: gap),
            _PtrBtn(
              icon: Icons.keyboard_double_arrow_down,
              accent: accent,
              size: size,
              onPress: onHard,
            ),
          ],
        ),
      ),
    );
  }
}

class _PtrBtn extends StatefulWidget {
  const _PtrBtn({
    required this.icon,
    required this.accent,
    required this.size,
    required this.onPress,
  });

  final IconData icon;
  final Color accent;
  final double size;
  final VoidCallback onPress;

  @override
  State<_PtrBtn> createState() => _PtrBtnState();
}

class _PtrBtnState extends State<_PtrBtn> {
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointer != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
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
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: pressed ? 0.22 : 0.08),
          borderRadius: BorderRadius.circular(widget.size > 40 ? 10 : 7),
          border: Border.all(
            color: widget.accent.withValues(alpha: pressed ? 0.95 : 0.55),
            width: 1.1,
          ),
        ),
        child: Icon(
          widget.icon,
          size: widget.size * 0.52,
          color: Colors.white.withValues(alpha: 0.92),
        ),
      ),
    );
  }
}
