import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'now_playing_orb.dart';

/// 色块外观的底栏：实心深色胶囊，选中项是一块更宽的日光黄，弹着滑过去。右侧仍是播放圈。
/// 可以按住左右滑：黄块跟手，松手落到最近的一项并切过去。
class BlockDock extends ConsumerStatefulWidget {
  const BlockDock({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  ConsumerState<BlockDock> createState() => _BlockDockState();
}

class _BlockDockState extends ConsumerState<BlockDock> {
  static const _height = 64.0;
  static const _pad = 7.0;

  /// 选中项的宽度是其他项的 1.4 倍。
  static const _wide = 1.4;

  static const _count = 3;

  /// 拖动中黄块的位置，以 Tab 序号为单位；没在拖时为 null。
  double? _drag;

  void _dragTo(double p) {
    final before = _drag?.round() ?? widget.index;
    setState(() => _drag = p.clamp(0.0, _count - 1.0));
    if (_drag!.round() != before) HapticFeedback.selectionClick();
  }

  void _dragEnd(double velocity) {
    // 带一点惯性：快速一甩能越过半格。
    final i = (_drag! + velocity * 0.08).round().clamp(0, _count - 1);
    if (i != _drag!.round()) HapticFeedback.selectionClick();
    setState(() => _drag = null);
    if (i != widget.index) widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    // 拖动时按离得最近的一项排版，字色和宽度跟着黄块走。
    final index = _drag?.round() ?? widget.index;
    final s = ref.watch(stringsProvider);
    final labels = [s.home, s.library, s.me];
    return Row(
      children: [
        Expanded(
          child: Container(
            height: _height,
            padding: const EdgeInsets.all(_pad),
            decoration: BoxDecoration(color: context.colors.glass, borderRadius: BorderRadius.circular(_height / 2)),
            child: LayoutBuilder(builder: (context, box) {
              final unit = box.maxWidth / (labels.length - 1 + _wide);
              double left(int i) => unit * (i + (i > index ? _wide - 1 : 0));
              double width(int i) => unit * (i == index ? _wide : 1);
              const d = Duration(milliseconds: 380);
              final bar = Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    key: const ValueKey('dock-pill'),
                    duration: _drag == null ? d : const Duration(milliseconds: 90),
                    curve: _drag == null ? Curves.easeOutBack : Curves.easeOut,
                    left: unit * (_drag ?? index),
                    width: width(index),
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: BlockTone.sun.of(context),
                        borderRadius: BorderRadius.circular((_height - 2 * _pad) / 2),
                      ),
                    ),
                  ),
                  for (var i = 0; i < labels.length; i++)
                    AnimatedPositioned(
                      duration: d,
                      curve: Motion.curve,
                      left: left(i),
                      width: width(i),
                      top: 0,
                      bottom: 0,
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (i != index) HapticFeedback.selectionClick();
                            widget.onTap(i);
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AnimatedDefaultTextStyle(
                                  duration: Motion.state,
                                  style: context.text.labelLarge!.copyWith(
                                    color: i == index ? kInk : Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  child: Text(labels[i], maxLines: 1),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _dragTo(d.localPosition.dx / unit - _wide / 2),
                onHorizontalDragUpdate: (d) => _dragTo(_drag! + d.delta.dx / unit),
                onHorizontalDragEnd: (d) => _dragEnd(d.velocity.pixelsPerSecond.dx / unit),
                onHorizontalDragCancel: () => setState(() => _drag = null),
                child: bar,
              );
            }),
          ),
        ),
        const SizedBox(width: 10),
        const NowPlayingOrb(),
      ],
    );
  }
}
