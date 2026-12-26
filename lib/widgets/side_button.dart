import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/block.dart';
import '../theme/tokens.dart';

/// -15 / +30：外侧大圆角、内侧小圆角，和中间的播放键拼成一条；按下变色并缩一点。
class SideButton extends StatefulWidget {
  const SideButton({
    super.key,
    required this.label,
    required this.semantics,
    required this.color,
    required this.textColor,
    required this.left,
    required this.onTap,
    this.fontSize = 20,
  });
  final String label;
  final String semantics;
  final Color color;
  final Color textColor;
  final bool left;
  final VoidCallback onTap;
  final double fontSize;

  @override
  State<SideButton> createState() => _SideButtonState();
}

class _SideButtonState extends State<SideButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final big = Radius.circular(_down ? 24 : 44);
    const small = Radius.circular(18);
    return Semantics(
      button: true,
      label: widget.semantics,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: Motion.state,
          curve: Motion.curve,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.horizontal(left: widget.left ? big : small, right: widget.left ? small : big),
          ),
          child: Text(widget.label, style: blockText(widget.fontSize, color: widget.textColor)),
        ),
      ),
    );
  }
}
