import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'now_playing_orb.dart';

/// 色块外观的底栏：实心深色胶囊，选中项是一块更宽的日光黄，弹着滑过去。右侧仍是播放圈。
class BlockDock extends ConsumerWidget {
  const BlockDock({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _height = 64.0;
  static const _pad = 7.0;

  /// 选中项的宽度是其他项的 1.4 倍。
  static const _wide = 1.4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: d,
                    curve: Curves.easeOutBack,
                    left: left(index),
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
                            onTap(i);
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
            }),
          ),
        ),
        const SizedBox(width: 10),
        const NowPlayingOrb(),
      ],
    );
  }
}
