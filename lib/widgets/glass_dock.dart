import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../theme/tokens.dart';
import 'glass.dart';
import 'now_playing_orb.dart';

/// 悬浮液态玻璃底栏（仿 iOS 26）：左侧三个 Tab 的胶囊，右侧播放圈，同一行。
///
/// 选中项下面是一块「透镜」：静止时是淡色胶囊；按下、拖动或切换时透镜被「提起」——
/// 变大、变透明、放大背后的图标，弹簧落到目标位置后再放下。可以按住在三个 Tab 间拖动。
class GlassDock extends ConsumerStatefulWidget {
  const GlassDock({super.key, required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  @override
  ConsumerState<GlassDock> createState() => _GlassDockState();
}

class _GlassDockState extends ConsumerState<GlassDock> with TickerProviderStateMixin {
  static const _height = 64.0;
  static const _pad = 5.0;
  static const _count = 3;
  // 阻尼比约 0.73：落位时轻微回弹一下，和系统透镜手感接近。
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 30);

  /// 透镜位置，以 Tab 序号为单位（1.5 = 第二、三个 Tab 中间）。
  late final AnimationController _pos = AnimationController.unbounded(vsync: this, value: widget.index.toDouble());

  /// 手指按着时为 1。
  late final AnimationController _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  late int _target = widget.index;
  bool _dragging = false;

  @override
  void didUpdateWidget(GlassDock old) {
    super.didUpdateWidget(old);
    // 从别处切了 Tab（如返回键）时透镜跟过去。
    if (widget.index != _target && !_dragging) _moveTo(widget.index);
  }

  @override
  void dispose() {
    _pos.dispose();
    _press.dispose();
    super.dispose();
  }

  void _moveTo(int i, {double velocity = 0}) {
    _target = i;
    _pos.animateWith(SpringSimulation(_spring, _pos.value, i.toDouble(), velocity));
  }

  void _select(int i) {
    _moveTo(i);
    widget.onTap(i);
  }

  /// 透镜被提起的程度：按住时为 1；移动中按离目标的距离，越近越放下。
  double get _lift => math.max(_press.value, math.min(1.0, (_pos.value - _target).abs() * 1.6));

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final simple = ref.watch(settingsProvider.select((x) => x.isSimple));
    final items = [
      (Icons.home_outlined, Icons.home_rounded, s.home),
      (Icons.library_music_outlined, Icons.library_music_rounded, s.library),
      (Icons.person_outline_rounded, Icons.person_rounded, simple ? s.settings : s.me),
    ];
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 2 * _pad) / _count;
            int indexAt(double x) => ((x - _pad) / w).floor().clamp(0, _count - 1);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _press.forward(),
              onTapCancel: () => _press.reverse(),
              onTapUp: (d) {
                _press.reverse();
                _select(indexAt(d.localPosition.dx));
              },
              onHorizontalDragStart: (d) {
                _dragging = true;
                _press.forward();
                _pos.value = ((d.localPosition.dx - _pad) / w - 0.5).clamp(-0.2, _count - 0.8);
              },
              onHorizontalDragUpdate: (d) {
                _pos.value = (_pos.value + d.delta.dx / w).clamp(-0.2, _count - 0.8);
              },
              onHorizontalDragEnd: (d) {
                _dragging = false;
                _press.reverse();
                final v = d.velocity.pixelsPerSecond.dx / w;
                // 带一点惯性：快速一甩能越过半格。
                final i = (_pos.value + v * 0.08).round().clamp(0, _count - 1);
                _moveTo(i, velocity: v);
                if (i != widget.index) widget.onTap(i);
              },
              onHorizontalDragCancel: () {
                _dragging = false;
                _press.reverse();
                _moveTo(widget.index);
              },
              child: SizedBox(
                height: _height,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pos, _press]),
                  builder: (context, _) => _bar(context, items, w, simple),
                ),
              ),
            );
          }),
        ),
        const SizedBox(width: 10),
        const NowPlayingOrb(),
      ],
    );
  }

  Widget _bar(BuildContext context, List<(IconData, IconData, String)> items, double w, bool simple) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = _lift;
    final p = _pos.value;
    final lens = Rect.fromLTWH(_pad + p * w, _pad, w, _height - 2 * _pad);
    // 提起时透镜横向长 16%、纵向长 32%，上下会探出底栏一点。
    final lifted = Rect.fromCenter(
      center: lens.center,
      width: lens.width * (1 + 0.16 * t),
      height: lens.height * (1 + 0.32 * t),
    );
    final on = simple ? c.textPrimary : c.accent;
    final off = simple ? c.textTertiary : c.textSecondary;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(child: Glass(child: SizedBox.expand())),
        // 静止时的淡色胶囊，提起时淡出。
        Positioned.fromRect(
          rect: lens,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.glassActive.withValues(alpha: c.glassActive.a * (1 - t)),
              borderRadius: BorderRadius.circular(lens.height / 2),
            ),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(_pad),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _DockTab(
                      icon: items[i].$1,
                      activeIcon: items[i].$2,
                      label: items[i].$3,
                      // 透镜盖住多少就染多少色；提起时颜色退掉，透镜里只看到放大的图标。
                      emphasis: (1 - (p - i).abs()).clamp(0.0, 1.0) * (1 - t),
                      selected: i == widget.index,
                      on: on,
                      off: off,
                      iconOnly: simple,
                      onTap: () => _select(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (t > 0.01)
          Positioned.fromRect(
            rect: lifted,
            child: IgnorePointer(child: _Lens(lift: t, size: lifted.size, dark: dark)),
          ),
      ],
    );
  }
}

/// 提起的透镜：放大背后的内容，边缘高光随提起程度渐显。
class _Lens extends StatelessWidget {
  const _Lens({required this.lift, required this.size, required this.dark});

  final double lift;
  final Size size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RawMagnifier(
          size: size,
          magnificationScale: 1 + 0.22 * lift,
          clipBehavior: Clip.antiAlias,
          decoration: MagnifierDecoration(
            shape: const StadiumBorder(),
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: (dark ? 0.3 : 0.12) * lift),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: GlassRimPainter(radius: size.height / 2, dark: dark, strength: lift),
          ),
        ),
      ],
    );
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.emphasis,
    required this.selected,
    required this.on,
    required this.off,
    required this.iconOnly,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// 0～1：被透镜盖住的程度，决定颜色。
  final double emphasis;
  final bool selected;
  final Color on;
  final Color off;
  final bool iconOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(off, on, emphasis)!;
    final strong = emphasis > 0.5;
    // 点击由底栏统一处理（要支持拖动）；这里只给读屏提供按钮语义。
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(strong ? activeIcon : icon, size: 22, color: color),
          if (!iconOnly) ...[
            const SizedBox(height: 2),
            ExcludeSemantics(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
