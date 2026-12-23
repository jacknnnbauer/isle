import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// 播放页封面：双击播放 / 暂停（不支持左右滑切集）。
/// 双击时封面弹一下（1 → 0.94 → 1.02 → 1，约 300ms），中央闪现切换后的状态图标（缩放 0.6→1 并淡出，约 600ms），
/// 并轻震一下。平时的缩放（播放 1.0 / 暂停 [pausedScale]）由外面的 [playing] 决定，弹跳叠加在上面。
/// 单击（手指一按下）封面就微微压下去（0.965），松手后弹簧回弹、略微过冲再落定，
/// 用原始指针事件做，不进手势竞争，所以没有双击判定的延迟，也不影响双击和下滑。
/// 只接管双击，下滑收起播放页（外层的竖向拖动）不受影响。
class CoverGestures extends StatefulWidget {
  const CoverGestures({
    super.key,
    required this.child,
    required this.playing,
    required this.onToggle,
    this.pausedScale = 1,
  });

  final Widget child;
  final bool playing;
  final VoidCallback onToggle;

  /// 单击按下时封面缩到多少。
  static const pressedScale = 0.965;

  /// 暂停时封面的缩放（丰富模式 0.92，简洁模式不缩放）。
  final double pausedScale;

  @override
  State<CoverGestures> createState() => _CoverGesturesState();
}

class _CoverGesturesState extends State<CoverGestures> with TickerProviderStateMixin {
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  late final _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  /// 按压程度：1 = 压到底，0 = 原样；回弹时会短暂小于 0（略微放大）。
  late final _press = AnimationController(vsync: this, lowerBound: -1, upperBound: 1, value: 0);

  static const _spring = SpringDescription(mass: 1, stiffness: 380, damping: 16);

  /// 闪现的图标：切换后的状态（暂停了显示暂停，开始播放显示播放）。
  bool _flashPlaying = false;

  static final _bounceScale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween<double>(begin: 1, end: 0.94).chain(CurveTween(curve: Curves.easeOut)), weight: 30),
    TweenSequenceItem(
        tween: Tween<double>(begin: 0.94, end: 1.02).chain(CurveTween(curve: Curves.easeOut)), weight: 40),
    TweenSequenceItem(tween: Tween<double>(begin: 1.02, end: 1).chain(CurveTween(curve: Curves.easeInOut)), weight: 30),
  ]);

  @override
  void dispose() {
    _bounce.dispose();
    _flash.dispose();
    _press.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent _) {
    _press.animateTo(1, duration: const Duration(milliseconds: 90), curve: Curves.easeOut);
  }

  void _up(PointerEvent _) => _press.animateWith(SpringSimulation(_spring, _press.value, 0, -4));

  void _onDoubleTap() {
    HapticFeedback.lightImpact();
    setState(() => _flashPlaying = !widget.playing);
    _bounce.forward(from: 0);
    _flash.forward(from: 0);
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: GestureDetector(
        onDoubleTap: _onDoubleTap,
        child: AnimatedScale(
          // 弹跳结束后过渡到正常的播放 / 暂停缩放。
          scale: widget.playing ? 1 : widget.pausedScale,
          duration: Motion.player,
          curve: Motion.curve,
          child: AnimatedBuilder(
            animation: Listenable.merge([_bounce, _flash, _press]),
            builder: (context, child) {
              final t = _flash.value;
              final press = 1 - (1 - CoverGestures.pressedScale) * _press.value;
              return Transform.scale(
                scale: (_bounce.isAnimating ? _bounceScale.transform(_bounce.value) : 1) * press,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    child!,
                    if (_flash.isAnimating)
                      IgnorePointer(
                        child: Opacity(
                          // 前 40% 保持清晰，之后淡出。
                          opacity: (1 - Curves.easeIn.transform(((t - 0.4) / 0.6).clamp(0.0, 1.0))),
                          child: Transform.scale(
                            scale: 0.6 + 0.4 * Curves.easeOutBack.transform(t.clamp(0.0, 1.0)),
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: const BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle),
                              child: Icon(
                                _flashPlaying ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                size: 40,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
