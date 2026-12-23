import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 播放页的声波进度条：一排高低不一的竖条，听过的部分亮起，章节开始处有一根细竖线。
/// 点哪跳哪，也能左右拖；手指一按下竖条整体长高（[WavePainter.lift] 0→1），松手恢复。
///
/// 波形是「伪波形」：不解码音频，用单集 id 做随机种子生成，同一集每次打开都一样。
class WaveSeekBar extends StatefulWidget {
  const WaveSeekBar({
    super.key,
    required this.value,
    required this.onChanged,
    required this.seed,
    required this.semanticLabel,
    this.chapters = const [],
    this.playedColor = Colors.white,
    this.height = WaveSeekBar.defaultHeight,
  });

  /// 0～1。
  final double value;
  final ValueChanged<double> onChanged;

  /// 生成波形用（单集 id）。
  final String seed;
  final String semanticLabel;

  /// 章节开始位置（0～1）。
  final List<double> chapters;
  final Color playedColor;

  /// 矮屏上传小一点。
  final double height;

  static const defaultHeight = 46.0;
  static const barCount = 56;

  /// 按住时竖条长高多少。
  static const liftScale = 0.28;

  /// 按 [seed] 生成 [barCount] 个 0～1 的高度：低频起伏 + 随机抖动，看起来像一段说话的音频。
  static List<double> shape(String seed) {
    var h = 0;
    for (final u in seed.codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    final rnd = math.Random(h);
    final phase = rnd.nextDouble() * math.pi * 2;
    return [
      for (var i = 0; i < barCount; i++)
        (0.28 + 0.32 * (0.5 + 0.5 * math.sin(i * 0.42 + phase)) + 0.4 * rnd.nextDouble()).clamp(0.18, 1.0),
    ];
  }

  @override
  State<WaveSeekBar> createState() => _WaveSeekBarState();
}

class _WaveSeekBarState extends State<WaveSeekBar> {
  bool _pressed = false;
  late List<double> _bars = WaveSeekBar.shape(widget.seed);

  @override
  void didUpdateWidget(WaveSeekBar old) {
    super.didUpdateWidget(old);
    if (old.seed != widget.seed) _bars = WaveSeekBar.shape(widget.seed);
  }

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  void _seek(Offset local, double width) {
    if (width <= 0) return;
    widget.onChanged((local.dx / width).clamp(0.0, 1.0));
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
      child: LayoutBuilder(
        builder: (context, box) => Listener(
          // 一按下就长高（不等拖动开始），松手恢复。
          onPointerDown: (_) => _set(true),
          onPointerUp: (_) => _set(false),
          onPointerCancel: (_) => _set(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              HapticFeedback.selectionClick();
              _seek(d.localPosition, box.maxWidth);
            },
            onHorizontalDragStart: (d) => _seek(d.localPosition, box.maxWidth),
            onHorizontalDragUpdate: (d) => _seek(d.localPosition, box.maxWidth),
            onHorizontalDragEnd: (_) => _set(false),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _pressed ? 1 : 0),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              builder: (_, lift, __) => CustomPaint(
                size: Size(box.maxWidth, widget.height),
                painter: WavePainter(
                  bars: _bars,
                  value: widget.value,
                  chapters: widget.chapters,
                  lift: lift,
                  playedColor: widget.playedColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  WavePainter({
    required this.bars,
    required this.value,
    required this.chapters,
    required this.lift,
    required this.playedColor,
  });

  final List<double> bars;
  final double value;
  final List<double> chapters;

  /// 按住程度 0～1（回弹时可能略超出）。
  final double lift;
  final Color playedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final n = bars.length;
    const gap = 2.0;
    final w = (size.width - gap * (n - 1)) / n;
    if (w <= 0) return;
    final mid = size.height / 2;
    // 平时竖条最高占 78%，按住时长高。
    final maxH = size.height * 0.78 * (1 + WaveSeekBar.liftScale * lift).clamp(0.0, 1 / 0.78);
    final played = Paint()..color = playedColor;
    final rest = Paint()..color = Colors.white.withValues(alpha: 0.24);
    for (var i = 0; i < n; i++) {
      final x = i * (w + gap);
      final h = math.max(3.0, maxH * bars[i]);
      // 当前位置落在这根竖条中间时，按比例把它劈成两色。
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, mid - h / 2, w, h), Radius.circular(w / 2));
      final split = value * size.width - x;
      if (split >= w) {
        canvas.drawRRect(r, played);
      } else if (split <= 0) {
        canvas.drawRRect(r, rest);
      } else {
        canvas.drawRRect(r, rest);
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(x, 0, split, size.height));
        canvas.drawRRect(r, played);
        canvas.restore();
      }
    }
    // 章节分隔（第一章从 0 开始，不画）。
    final mark = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final c in chapters) {
      if (c <= 0.005 || c >= 0.995) continue;
      final x = c * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), mark);
    }
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.value != value ||
      old.lift != lift ||
      old.bars != bars ||
      old.playedColor != playedColor ||
      old.chapters != chapters;
}
