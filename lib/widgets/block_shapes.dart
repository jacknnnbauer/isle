import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// 花边形：半径随角度起伏 [petals] 次，[depth] 是起伏幅度（相对半径）。
Path flowerPath(Size size, {int petals = 12, double depth = 0.06, double turn = 0}) {
  final path = Path();
  final cx = size.width / 2, cy = size.height / 2;
  const steps = 180;
  for (var i = 0; i < steps; i++) {
    final t = i / steps * math.pi * 2;
    final r = 1 - depth + depth * math.cos(petals * t + turn);
    final x = cx + cx * r * math.cos(t), y = cy + cy * r * math.sin(t);
    i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
  }
  return path..close();
}

/// 一块花边形色块，可以放内容（居中）。
class Flower extends StatelessWidget {
  const Flower({
    super.key,
    required this.size,
    required this.color,
    this.petals = 12,
    this.depth = 0.06,
    this.turn = 0,
    this.child,
  });

  /// 四瓣，用在角落里。
  const Flower.clover({super.key, required this.size, required this.color, this.child})
      : petals = 4,
        depth = 0.17,
        turn = math.pi;

  final double size;
  final Color color;
  final int petals;
  final double depth;
  final double turn;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _FlowerPainter(color, petals, depth, turn),
        child: child == null ? null : SizedBox.square(dimension: size, child: Center(child: child)),
      );
}

class _FlowerPainter extends CustomPainter {
  _FlowerPainter(this.color, this.petals, this.depth, this.turn);
  final Color color;
  final int petals;
  final double depth;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(flowerPath(size, petals: petals, depth: depth, turn: turn), Paint()..color = color);

  @override
  bool shouldRepaint(_FlowerPainter old) =>
      old.color != color || old.petals != petals || old.depth != depth || old.turn != turn;
}

/// 播放时慢慢转（24 秒一圈），暂停时停在原处。系统开了「减少动画」就不转。
class Spinning extends StatefulWidget {
  const Spinning({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<Spinning> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  void _sync() {
    final run = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (run && !_turn.isAnimating) _turn.repeat();
    if (!run) _turn.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Spinning old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: RotationTransition(turns: _turn, child: widget.child));
}

/// 波浪进度线：听过的部分是一条波浪，播放时往前游，暂停时慢慢拉平成直线；没听的是细直线。
class WavyLine extends StatefulWidget {
  const WavyLine({
    super.key,
    required this.value,
    required this.playing,
    required this.color,
    required this.track,
    this.lift = 0,
    this.marks = const [],
    this.height = 18,
  });

  /// 0～1。
  final double value;
  final bool playing;
  final Color color;
  final Color track;

  /// 按住程度 0～1：线变粗、波浪变高。
  final double lift;

  /// 章节位置（0～1）。
  final List<double> marks;
  final double height;

  @override
  State<WavyLine> createState() => _WavyLineState();
}

class _WavyLineState extends State<WavyLine> with TickerProviderStateMixin {
  late final _phase = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _amp =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: widget.playing ? 1 : 0);

  void _sync() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.playing) {
      if (!still && !_phase.isAnimating) _phase.repeat();
      _amp.forward();
    } else {
      _amp.reverse().whenComplete(() {
        if (mounted && !widget.playing) _phase.stop();
      });
    }
    if (still) _phase.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WavyLine old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) _sync();
  }

  @override
  void dispose() {
    _phase.dispose();
    _amp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _WavyPainter(this, Listenable.merge([_phase, _amp])),
        ),
      );
}

class _WavyPainter extends CustomPainter {
  _WavyPainter(this.s, Listenable repaint)
      : w = s.widget,
        super(repaint: repaint);
  final _WavyLineState s;
  final WavyLine w;

  static const _wave = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 5 + 2 * w.lift;
    final mid = size.height / 2;
    final amp = 4.5 * Curves.easeInOut.transform(s._amp.value) * (1 + 0.5 * w.lift);
    final x0 = stroke / 2, x1 = size.width - stroke / 2;
    final head = x0 + (x1 - x0) * w.value.clamp(0.0, 1.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = stroke;
    // 没听的部分，和波浪之间留一点空。
    final rest = head + stroke + 4;
    if (rest < x1) canvas.drawLine(Offset(rest, mid), Offset(x1, mid), paint..color = w.track);
    final path = Path()..moveTo(x0, mid);
    final shift = s._phase.value * _wave;
    for (var x = x0; x <= head; x += 2) {
      // 起点处收平，免得线头上下跳。
      final ease = ((x - x0) / 12).clamp(0.0, 1.0);
      path.lineTo(x, mid + amp * ease * math.sin((x - shift) / _wave * math.pi * 2));
    }
    canvas.drawPath(path, paint..color = w.color);
    if (head - x0 < 1) canvas.drawCircle(Offset(x0, mid), stroke / 2, Paint()..color = w.color);
    // 章节分隔（第一章从 0 开始，不画）。
    for (final m in w.marks) {
      if (m <= 0.005 || m >= 0.995) continue;
      final x = x0 + (x1 - x0) * m;
      canvas.drawCircle(Offset(x, mid + 12), 2, Paint()..color = x <= head ? w.color : w.track);
    }
  }

  @override
  bool shouldRepaint(_WavyPainter old) =>
      old.w.value != w.value ||
      old.w.color != w.color ||
      old.w.track != w.track ||
      old.w.lift != w.lift ||
      old.w.marks != w.marks;
}

/// 播放页的波浪进度条：点哪跳哪，可左右拖；按住时线变粗、波浪变高。
class WavySeekBar extends StatefulWidget {
  const WavySeekBar({
    super.key,
    required this.value,
    required this.playing,
    required this.onChanged,
    required this.semanticLabel,
    required this.color,
    required this.track,
    this.marks = const [],
  });

  final double value;
  final bool playing;
  final ValueChanged<double> onChanged;
  final String semanticLabel;
  final Color color;
  final Color track;
  final List<double> marks;

  @override
  State<WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<WavySeekBar> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final pct = (widget.value * 100).round();
    return Semantics(
      slider: true,
      label: widget.semanticLabel,
      value: '$pct%',
      increasedValue: '${math.min(100, pct + 5)}%',
      decreasedValue: '${math.max(0, pct - 5)}%',
      onIncrease: () => widget.onChanged(math.min(1, widget.value + 0.05)),
      onDecrease: () => widget.onChanged(math.max(0, widget.value - 0.05)),
      child: LayoutBuilder(builder: (context, box) {
        void seek(Offset p) => widget.onChanged((p.dx / box.maxWidth).clamp(0.0, 1.0));
        return Listener(
          onPointerDown: (_) => _set(true),
          onPointerUp: (_) => _set(false),
          onPointerCancel: (_) => _set(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              HapticFeedback.selectionClick();
              seek(d.localPosition);
            },
            onHorizontalDragStart: (d) => seek(d.localPosition),
            onHorizontalDragUpdate: (d) => seek(d.localPosition),
            child: SizedBox(
              height: Space.minTap,
              child: Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _pressed ? 1 : 0),
                  duration: const Duration(milliseconds: 180),
                  builder: (_, lift, __) => WavyLine(
                    value: widget.value,
                    playing: widget.playing,
                    color: widget.color,
                    track: widget.track,
                    lift: lift,
                    marks: widget.marks,
                    height: 30,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// 色块外观的播放键：暂停时是胶囊，播放时弹成圆角方块；按下缩一点。
class MorphPlayButton extends StatefulWidget {
  const MorphPlayButton({
    super.key,
    required this.playing,
    required this.label,
    required this.onTap,
    required this.color,
    required this.iconColor,
    this.width,
    this.height = 62,
    this.iconSize = 34,
    this.buffering = false,
    this.hint,
    this.onHoldStart,
    this.onHoldEnd,
  });

  final bool playing;
  final bool buffering;
  final String label;
  final String? hint;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;

  /// 不给就撑满可用宽度。
  final double? width;
  final double height;
  final double iconSize;

  /// 长按（播放页临时 2×）。
  final VoidCallback? onHoldStart;
  final VoidCallback? onHoldEnd;

  @override
  State<MorphPlayButton> createState() => _MorphPlayButtonState();
}

class _MorphPlayButtonState extends State<MorphPlayButton> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Semantics(
      button: true,
      label: w.label,
      hint: w.hint,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: () {
            HapticFeedback.lightImpact();
            w.onTap();
          },
          onLongPressStart: w.onHoldStart == null
              ? null
              : (_) {
                  _set(true);
                  w.onHoldStart!();
                },
          onLongPressEnd: w.onHoldEnd == null
              ? null
              : (_) {
                  _set(false);
                  w.onHoldEnd!();
                },
          child: AnimatedScale(
            scale: _down ? 0.94 : 1,
            duration: Motion.tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              width: w.width,
              height: w.height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: w.color,
                borderRadius: BorderRadius.circular(w.playing ? w.height * 0.3 : w.height / 2),
              ),
              child: w.playing && w.buffering
                  ? SizedBox.square(
                      dimension: w.iconSize * 0.75,
                      child:
                          CircularProgressIndicator(strokeWidth: 3.5, color: w.iconColor, strokeCap: StrokeCap.round),
                    )
                  : Icon(w.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: w.iconSize, color: w.iconColor),
            ),
          ),
        ),
      ),
    );
  }
}
