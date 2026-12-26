import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';
import 'common.dart';

/// 话题卡片的配色（底色, 文字色），与 [SX.categories] 去掉「全部」后的 6 个话题一一对应。
const topicPalette = [
  (Color(0xFF22303C), Color(0xFFF4E3C3)),
  (Color(0xFFF6E1D6), Color(0xFF8A2F10)),
  (Color(0xFFE7DDCF), Color(0xFF5A2C20)),
  (Color(0xFFDCE3EE), Color(0xFF22303C)),
  (Color(0xFFDDE6E1), Color(0xFF2F5D50)),
  (Color(0xFFF5E6A8), Color(0xFF3A2E14)),
];

/// 两列话题卡片：话题名 + 副标题 + 角落半透明大圆（封面同款图形）。
/// 搜索页点了按话题搜，首页点了切到对应分类；[onTap] 收到话题下标（0 = 科技）。
class TopicGrid extends ConsumerWidget {
  const TopicGrid({super.key, required this.onTap});
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    if (context.colors.block) return _blocks(context, s);
    return GridView.count(
      crossAxisCount: isWide(context) ? 3 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: Space.page),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.7,
      children: [
        for (var i = 0; i < topicPalette.length; i++)
          Semantics(
            button: true,
            child: Clickable(
              hover: Hover.lift,
              onTap: () => onTap(i),
              child: Container(
                padding: const EdgeInsets.all(16),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: topicPalette[i].$1, borderRadius: BorderRadius.circular(Radii.cover)),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      right: -34,
                      bottom: -38,
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(color: topicPalette[i].$2.withAlpha(41), shape: BoxShape.circle),
                      ),
                    ),
                    Text(s.categories[i + 1],
                        style:
                            context.text.titleSmall?.copyWith(color: topicPalette[i].$2, fontWeight: FontWeight.w800)),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Text(s.categorySubs[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall
                              ?.copyWith(color: topicPalette[i].$2.withAlpha(204), fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// 色块外观：每个话题一个颜色、一种花边。
  Widget _blocks(BuildContext context, S s) {
    const looks = [
      (BlockTone.sky, 6, 0.10),
      (BlockTone.green, 8, 0.09),
      (BlockTone.tomato, 4, 0.17),
      (BlockTone.lilac, 12, 0.06),
      (BlockTone.blue, 6, 0.10),
      (BlockTone.sun, 12, 0.06),
    ];
    return GridView.count(
      crossAxisCount: isWide(context) ? 3 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.55,
      children: [
        for (final (i, (tone, petals, depth)) in looks.indexed)
          Semantics(
            button: true,
            child: Clickable(
              hover: Hover.lift,
              onTap: () => onTap(i),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
                child: Stack(
                  children: [
                    Positioned(
                      right: -28,
                      bottom: -38,
                      child: Flower(size: 88, petals: petals, depth: depth, color: tone.partner.of(context)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 15, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.categories[i + 1],
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(21, color: tone.on)),
                          const SizedBox(height: 4),
                          Text(s.categorySubs[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
