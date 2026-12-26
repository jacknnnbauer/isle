import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../platform.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';

/// 按当前界面模式渲染丰富版或简洁版页面。
class ModeSwitch extends ConsumerWidget {
  const ModeSwitch({super.key, required this.rich, required this.simple, this.block});
  final Widget rich;
  final Widget simple;

  /// 「色块」外观单独的页面；没给就用 [rich]（颜色和小组件会跟着主题变）。
  final Widget? block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSimple = ref.watch(settingsProvider.select((s) => s.isSimple));
    final isBlock = ref.watch(settingsProvider.select((s) => s.isBlock));
    if (isSimple) return simple;
    return isBlock ? block ?? rich : rich;
  }
}

/// 打开节目详情：留在当前 Tab 的导航栈里。
/// 新页面开在哪一层：资料库 Tab 里留在资料库；搜索页、播放页（不在 Tab 里）叠在它们上面；其余在首页 Tab。
String _baseFor(BuildContext context) {
  final path = GoRouterState.of(context).uri.path;
  for (final base in const ['/library', '/search', '/player']) {
    if (path.startsWith(base)) return base;
  }
  return '';
}

/// 打开单集详情，规则同 [openShow]。
void openEpisode(BuildContext context, String id) =>
    context.push('${_baseFor(context)}/episode/${Uri.encodeComponent(id)}');

/// 打开节目详情：留在当前 Tab，或叠在搜索页 / 播放页上，返回回到原来的页面。
void openShow(BuildContext context, String id) => context.push('${_baseFor(context)}/show/$id');

/// 开始播放后展开播放页。电脑版一直看得到正在播放，不用跳过去。
void openPlayer(BuildContext context) {
  if (!isDesktop) context.push('/player');
}

/// 鼠标指上去的样子：不变、浮起一点（封面、卡片）、垫一层淡底色（列表行）。
enum Hover { none, lift, row }

/// 能点的区域。电脑上鼠标移上去变成手形，按下缩一点、松开弹回来；手机上只负责点击。
class Clickable extends StatefulWidget {
  const Clickable(
      {super.key,
      required this.onTap,
      required this.child,
      this.onLongPress,
      this.onSecondaryTap,
      this.hover = Hover.none});
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;
  final Hover hover;
  final Widget child;

  @override
  State<Clickable> createState() => _ClickableState();
}

class _ClickableState extends State<Clickable> {
  /// 按下的这一下归最里面的那个，外面的不跟着缩。
  static int? _claimed;

  bool _over = false;
  double _press = 1;

  void _down(PointerDownEvent e) {
    if (_claimed == e.pointer || widget.onTap == null) return;
    _claimed = e.pointer;
    // 不管多大，边上都只收进去几个像素。
    final width = context.size?.width ?? 100;
    setState(() => _press = (1 - 7 / width).clamp(0.9, 0.99));
  }

  void _up(PointerEvent _) {
    if (_press != 1) setState(() => _press = 1);
  }

  @override
  Widget build(BuildContext context) {
    final tap = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onSecondaryTap: widget.onSecondaryTap,
      child: widget.child,
    );
    if (!isDesktop) return tap;
    final active = widget.onTap != null;
    final over = active && _over && widget.hover != Hover.none;
    final lift = over && widget.hover == Hover.lift ? 1.025 : 1.0;
    Widget child = AnimatedScale(
      scale: _press * lift,
      duration: _press < 1 ? const Duration(milliseconds: 90) : const Duration(milliseconds: 320),
      curve: _press < 1 ? Curves.easeOut : Curves.easeOutBack,
      child: tap,
    );
    if (widget.hover == Hover.row) {
      child = Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Positioned(
            left: -10,
            right: -10,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: over ? 1 : 0,
                duration: Motion.state,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colors.textPrimary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      );
    }
    return MouseRegion(
      cursor: active ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Listener(onPointerDown: _down, onPointerUp: _up, onPointerCancel: _up, child: child),
    );
  }
}

/// ≥44pt 的图标按钮，带无障碍标签。
class TapIcon extends StatelessWidget {
  const TapIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.size = 24,
    this.background,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final double size;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Clickable(
        onTap: onTap,
        child: _HoverCircle(
          color: color ?? context.colors.textPrimary,
          background: background,
          child: AnimatedSwitcher(
            duration: Motion.state,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
            child: Icon(icon, key: ValueKey(icon), size: size, color: color ?? context.colors.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// 图标按钮的底：鼠标指上去，图标后面长出一个淡淡的圆。
class _HoverCircle extends StatefulWidget {
  const _HoverCircle({required this.color, required this.background, required this.child});
  final Color color;
  final Color? background;
  final Widget child;

  @override
  State<_HoverCircle> createState() => _HoverCircleState();
}

class _HoverCircleState extends State<_HoverCircle> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: Space.minTap,
      height: Space.minTap,
      alignment: Alignment.center,
      decoration: widget.background == null ? null : BoxDecoration(color: widget.background, shape: BoxShape.circle),
      child: widget.child,
    );
    if (!isDesktop) return box;
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            scale: _over ? 1 : 0.5,
            duration: Motion.state,
            curve: Motion.curve,
            child: AnimatedOpacity(
              opacity: _over ? 1 : 0,
              duration: Motion.state,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: widget.color.withValues(alpha: 0.12), shape: BoxShape.circle),
              ),
            ),
          ),
          box,
        ],
      ),
    );
  }
}

/// 区块标题 + 右侧「查看全部」。
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.page),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleMedium)),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: context.colors.textTertiary,
              ),
              child: Text(action!, style: context.text.labelLarge?.copyWith(color: context.colors.textTertiary)),
            ),
        ],
      ),
    );
  }
}

/// 电脑上鼠标变成手形；自己处理按下效果的按钮用。
class HandCursor extends StatelessWidget {
  const HandCursor({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => isDesktop ? MouseRegion(cursor: SystemMouseCursors.click, child: child) : child;
}

/// 胶囊按钮：主按钮（accent）、深色、描边三种。
enum PillKind { accent, dark, outline }

class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = PillKind.accent,
    this.icon,
    this.height = 52,
    this.radius = Radii.button,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onTap;
  final PillKind kind;
  final IconData? icon;
  final double height;
  final double radius;
  final bool expand;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, border) = switch (widget.kind) {
      PillKind.accent => (c.accent, c.onAccent, c.accent),
      PillKind.dark => (c.textPrimary, c.bg, c.textPrimary),
      PillKind.outline => (c.surface, c.textPrimary, c.divider),
    };
    // 色块外观：全圆角、不描边。
    final radius = c.block ? widget.height / 2 : widget.radius;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: 20, color: fg),
          const SizedBox(width: 6),
        ],
        // 放不下时等比缩小而不是截断（英文「Subscribe」在节目页半宽按钮里曾显示成「Subscri…」）。
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              style: context.text.bodyLarge?.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: HandCursor(
          child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: Motion.tap,
          child: AnimatedContainer(
            duration: Motion.state,
            curve: Motion.curve,
            height: widget.height,
            // 撑满宽度的按钮两侧留白小一些，并排两个时文字能按原字号放下，两边字号一致。
            padding: EdgeInsets.symmetric(horizontal: widget.expand ? 16 : 22),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(radius),
              border: c.block ? null : Border.all(color: border),
            ),
            child: content,
          ),
        ),
      )),
    );
  }
}

/// 开关：52×32，开为 accent。
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.onTone = false,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  /// 放在彩色色块上：深浅色都用墨色，跟着色块走，不跟页面底色走。
  final bool onTone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = onTone ? kInk : (c.block ? c.textPrimary : c.accent);
    final off = onTone ? const Color(0x4017130F) : c.switchOff;
    return Semantics(
      toggled: value,
      label: label,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: SizedBox(
          width: 52,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: Motion.state,
              width: 52,
              height: 32,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? on : off,
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedAlign(
                duration: Motion.state,
                curve: Motion.curve,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                // 色块外观：打开时圆点变成小方块，和播放键是同一套动作。
                child: AnimatedContainer(
                  duration: Motion.state,
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: c.block && value ? c.glassActive : Colors.white,
                    borderRadius: BorderRadius.circular(c.block && value ? 8 : 13),
                    boxShadow: c.block
                        ? null
                        : const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 分段控件：底色轨道 + 白色选中块，手感和底栏透镜一致——弹簧滑过去（略带回弹），按下 / 滑动时选中块
/// 「浮起」（放大、阴影加深），落位后放下；滑动中两侧文字按覆盖程度渐变颜色。可以按住左右拖，松手吸附到最近的一项。
/// 切到新的一项轻震一下，拖动经过每一项也轻震（selectionClick）。放不下的文字等比缩小，不截断。
class Segmented extends StatefulWidget {
  const Segmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  State<Segmented> createState() => _SegmentedState();
}

class _SegmentedState extends State<Segmented> with TickerProviderStateMixin {
  static const _pad = 4.0;
  static const _height = 44.0;
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 30);

  /// 选中块的位置，以项为单位。
  late final AnimationController _pos = AnimationController.unbounded(vsync: this, value: widget.index.toDouble());

  /// 手指按着时为 1（选中块浮起）。
  late final AnimationController _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  late int _target = widget.index;
  bool _dragging = false;

  /// 拖动时选中块当前停在哪一项，换项时轻震。
  int _dragSlot = 0;

  /// 浮起程度：按住为 1；移动中按离目标的距离，越近越放下（同底栏透镜）。
  double get _lift => math.max(_press.value, math.min(1.0, (_pos.value - _target).abs() * 1.6));

  @override
  void initState() {
    super.initState();
    // 色块外观不画滑块，这两个控制器不会被用到；late 变量若拖到 dispose 才创建会报错，先建好。
    _pos;
    _press;
  }

  @override
  void didUpdateWidget(Segmented old) {
    super.didUpdateWidget(old);
    if (widget.index != old.index && !_dragging && widget.index != _target) _moveTo(widget.index);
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

  void _select(int i, {double velocity = 0}) {
    _moveTo(i, velocity: velocity);
    if (i != widget.index) {
      HapticFeedback.selectionClick();
      widget.onChanged(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.labels.length;
    // 色块外观：一排胶囊，选中的弹成小圆角方块。
    if (c.block) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: _height,
          child: Row(
            children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                BlockChip(
                  label: widget.labels[i],
                  selected: i == widget.index,
                  onTap: () {
                    if (i == widget.index) return;
                    _target = i;
                    _pos.value = i.toDouble();
                    widget.onChanged(i);
                  },
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(_pad),
      decoration: BoxDecoration(color: c.segmentTrack, borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth / n;
        int indexAt(double x) => (x / w).floor().clamp(0, n - 1);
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
            _pos.value = (d.localPosition.dx / w - 0.5).clamp(0.0, n - 1.0);
            _dragSlot = _pos.value.round();
          },
          onHorizontalDragUpdate: (d) {
            _pos.value = (_pos.value + d.delta.dx / w).clamp(-0.15, n - 0.85);
            final slot = _pos.value.round().clamp(0, n - 1);
            if (slot != _dragSlot) {
              _dragSlot = slot;
              HapticFeedback.selectionClick();
            }
          },
          onHorizontalDragEnd: (d) {
            _dragging = false;
            _press.reverse();
            final v = d.velocity.pixelsPerSecond.dx / w;
            final i = (_pos.value + v * 0.08).round().clamp(0, n - 1);
            // 拖动经过时已经震过，这里不再重复震。
            _moveTo(i, velocity: v);
            if (i != widget.index) widget.onChanged(i);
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
              builder: (context, _) {
                final p = _pos.value;
                final t = _lift;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: p * w,
                      top: 0,
                      bottom: 0,
                      width: w,
                      // 浮起：横向放大 6%、纵向 12%，阴影加深。
                      child: Transform.scale(
                        scaleX: 1 + 0.06 * t,
                        scaleY: 1 + 0.12 * t,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Color.lerp(const Color(0x1A111113), const Color(0x33111113), t)!,
                                blurRadius: 3 + 9 * t,
                                offset: Offset(0, 1 + 3 * t),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: Semantics(
                              selected: i == widget.index,
                              button: true,
                              onTap: () => _select(i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      widget.labels[i],
                                      maxLines: 1,
                                      style: context.text.labelLarge?.copyWith(
                                        color: Color.lerp(
                                            c.textSecondary, c.textPrimary, (1 - (p - i).abs()).clamp(0.0, 1.0)),
                                        // 字重不随动画变：变粗变细会让文字宽度跳动。
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      }),
    );
  }
}

/// 选中时从圆胶囊弹成小圆角方块。
class BlockChip extends StatelessWidget {
  const BlockChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!selected) HapticFeedback.selectionClick();
          onTap();
        },
        child: Center(
          widthFactor: 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 17),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? c.textPrimary : c.surface,
              borderRadius: BorderRadius.circular(selected ? 13 : 21),
            ),
            child: Text(
              label,
              maxLines: 1,
              style: context.text.labelLarge
                  ?.copyWith(color: selected ? c.bg : c.textPrimary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// 后退 15 / 快进 30 图标。
class SkipIcon extends StatelessWidget {
  const SkipIcon({super.key, required this.seconds, required this.color, this.size = 34});
  final int seconds;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final forward = seconds > 0;
    final icon = Icon(Icons.replay_rounded, size: size, color: color);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          forward ? Transform.flip(flipX: true, child: icon) : icon,
          Padding(
            padding: EdgeInsets.only(top: size * 0.08),
            child: Text(
              '${seconds.abs()}',
              style: TextStyle(color: color, fontSize: size * 0.24, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// 倍速显示：1× / 1.25× / 1.5×（整数不带「.0」）。
String speedLabel(double speed) => '${speed == speed.roundToDouble() ? speed.toInt() : speed}×';

/// 点一下就切换数值的设置项：轻震一下（选择反馈），再执行。
VoidCallback withTick(VoidCallback action) => () {
      HapticFeedback.selectionClick();
      action();
    };

/// 数值变化时「跳」一下：新值从下方弹上来、略微冲过头再回落，旧值快速淡出。
/// 用在点一下就切换的设置值上（默认倍速、自动下载等）。
class BumpText extends StatelessWidget {
  const BumpText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: Motion.sheet,
      reverseDuration: Motion.tap,
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerRight,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) {
        final incoming = child.key == ValueKey(text);
        if (!incoming) return FadeTransition(opacity: animation, child: child);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(animation),
            child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(animation), child: child),
          ),
        );
      },
      child: Text(text, key: ValueKey(text), style: style),
    );
  }
}
