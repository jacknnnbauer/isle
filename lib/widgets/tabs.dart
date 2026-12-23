import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// 节目页的 单集 / 关于 / 相似节目：等宽三栏，强调色下划线带一点回弹滑到选中项，文字颜色渐变，切换时轻震。
class ShowTabs extends StatelessWidget {
  const ShowTabs({super.key, required this.index, required this.labels, required this.onChanged});
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Space.page),
      height: 48,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth / labels.length;
        const inset = 18.0;
        return Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == index) return;
                          HapticFeedback.selectionClick();
                          onChanged(i);
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: Motion.state,
                            curve: Motion.curve,
                            style: (context.text.bodyMedium ?? const TextStyle()).copyWith(
                              fontWeight: FontWeight.w700,
                              color: i == index ? c.textPrimary : c.textTertiary,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(labels[i], maxLines: 1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            AnimatedPositioned(
              duration: Motion.dock,
              curve: Curves.easeOutBack,
              left: index * w + inset,
              width: w - inset * 2,
              bottom: 0,
              height: 2.5,
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// 切换 Tab 后内容的进场：从切换方向那侧轻轻滑入并淡入（约 280ms）。
/// [animate] 为 false 时直接显示——只在刚切换时动，滚动时新出现的行不动。
class TabEnter extends StatelessWidget {
  const TabEnter({super.key, required this.direction, required this.animate, required this.child});
  final int direction;
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Motion.curve,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(24.0 * direction * (1 - t), 0), child: child),
      ),
    );
  }
}

/// 小号两段切换（全部 / 未播）：底色轨道 + 白色选中块滑动，切换时轻震。
class MiniSegment extends StatelessWidget {
  const MiniSegment({super.key, required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.text.labelLarge ?? const TextStyle();
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.segmentTrack, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              button: true,
              selected: i == index,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i == index) return;
                  HapticFeedback.selectionClick();
                  onChanged(i);
                },
                child: AnimatedContainer(
                  duration: Motion.state,
                  curve: Motion.curve,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? c.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: i == index
                        ? const [BoxShadow(color: Color(0x14111113), blurRadius: 3, offset: Offset(0, 1))]
                        : null,
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.state,
                    style: style.copyWith(
                      fontWeight: FontWeight.w600,
                      color: i == index ? c.textPrimary : c.textSecondary,
                    ),
                    child: Text(labels[i], maxLines: 1),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
