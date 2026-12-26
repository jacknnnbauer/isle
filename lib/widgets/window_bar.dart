import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/player.dart';
import '../state/settings.dart';
import '../state/window.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';
import 'common.dart';

/// 能拖动窗口的空白处；双击最大化 / 还原。垫在按钮下面用。
/// 直接看鼠标事件，不用 GestureDetector：它单独在这里时一按下就算拖动，双击也只认 40～300 毫秒，
/// Windows 上默认是 500 毫秒以内都算。
class WindowDragArea extends ConsumerStatefulWidget {
  const WindowDragArea({super.key, this.onDoubleTap});
  final VoidCallback? onDoubleTap;

  @override
  ConsumerState<WindowDragArea> createState() => _WindowDragAreaState();
}

class _WindowDragAreaState extends ConsumerState<WindowDragArea> {
  /// 正按着的这一下；开始拖动后清空。
  PointerDownEvent? _press;

  /// 上一次单击，等着看是不是双击。
  PointerDownEvent? _click;

  void _down(PointerDownEvent e) => _press = e.buttons == kPrimaryButton ? e : null;

  void _move(PointerMoveEvent e) {
    final press = _press;
    if (press == null || (e.position - press.position).distance <= 3) return;
    _press = _click = null;
    ref.read(windowProvider.notifier).drag();
  }

  void _up(PointerUpEvent e) {
    final press = _press, click = _click;
    _press = null;
    if (press == null) return;
    final twice = click != null &&
        press.timeStamp - click.timeStamp <= const Duration(milliseconds: 500) &&
        (press.position - click.position).distance <= 6;
    _click = twice ? null : press;
    if (twice) (widget.onDoubleTap ?? ref.read(windowProvider.notifier).toggleMaximize)();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: (_) => _press = null,
      );
}

/// 顶上的一行：[child] 里没有按钮的地方都能拖窗口。
class WindowBar extends StatelessWidget {
  const WindowBar({super.key, required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Stack(fit: StackFit.expand, children: [const WindowDragArea(), child]),
      );
}

/// 迷你小窗、最小化、最大化、关闭：和导航一样的黑色胶囊，指到哪个，哪个变成一块颜色，关闭是一朵花。
class WindowButtons extends ConsumerWidget {
  const WindowButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final maximized = ref.watch(windowProvider.select((w) => w.maximized));
    final hasEpisode = ref.watch(playerProvider.select((p) => p.episode != null));
    final window = ref.read(windowProvider.notifier);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 36,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF38323F) : kInk,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasEpisode)
            _WindowButton(
              icon: Icons.picture_in_picture_alt_rounded,
              iconSize: 15,
              label: s.miniPlayer,
              tone: BlockTone.lilac,
              onTap: () => window.setMini(true),
            ),
          _WindowButton(
              icon: Icons.remove_rounded, label: s.windowMinimize, tone: BlockTone.sun, onTap: window.minimize),
          _WindowButton(
            icon: maximized ? Icons.filter_none_rounded : Icons.crop_square_rounded,
            iconSize: maximized ? 13 : 17,
            label: maximized ? s.windowRestore : s.windowMaximize,
            tone: BlockTone.green,
            onTap: window.toggleMaximize,
          ),
          _WindowButton(
            icon: Icons.close_rounded,
            label: s.windowClose,
            tone: BlockTone.tomato,
            flower: true,
            onTap: window.close,
          ),
        ],
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  const _WindowButton({
    required this.icon,
    required this.label,
    required this.tone,
    required this.onTap,
    this.iconSize = 18,
    this.flower = false,
  });
  final IconData icon;
  final String label;
  final BlockTone tone;
  final VoidCallback onTap;
  final double iconSize;
  final bool flower;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.tone.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Tooltip(
            message: widget.label,
            excludeFromSemantics: true,
            waitDuration: const Duration(milliseconds: 500),
            child: Clickable(
              onTap: widget.onTap,
              child: SizedBox(
                width: 34,
                height: 28,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedScale(
                      scale: _hover ? 1 : 0,
                      duration: const Duration(milliseconds: 260),
                      curve: _hover ? Curves.easeOutBack : Motion.curve,
                      child: widget.flower
                          ? Flower(size: 28, color: color, petals: 8, depth: 0.1)
                          : Container(
                              width: 32,
                              height: 26,
                              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(13)),
                            ),
                    ),
                    TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: _hover ? widget.tone.on : Colors.white),
                      duration: Motion.state,
                      builder: (_, color, __) => AnimatedSwitcher(
                        duration: Motion.state,
                        child: Icon(widget.icon, key: ValueKey(widget.icon), size: widget.iconSize, color: color),
                      ),
                    ),
                  ],
                ),
              ),
            )),
      ),
    );
  }
}
