import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sample_data.dart';
import '../state/feeds.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';

/// 节目页单集列表的位置：RSS 还在读时显示加载中，失败时显示原因和重试。
/// 只在这个节目还没有任何单集时出现（有缓存时后台刷新不打扰）。
/// [footer] 放在列表末尾：先显示了最近几集时，说明更早的还在读，或者读不到。
class FeedLoadStatus extends ConsumerWidget {
  const FeedLoadStatus({super.key, required this.showId, required this.hasEpisodes, this.footer = false});
  final String showId;
  final bool hasEpisodes;
  final bool footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(feedLoadProvider)[showId];
    // 读完了但一集都没有：导入的是文章订阅源。
    final empty = !footer &&
        !hasEpisodes &&
        status == null &&
        ref.watch(feedsProvider.select((f) => f[showId] != null && !f[showId]!.partial));
    if (empty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.xxl),
        child: Text(ref.watch(stringsProvider).noAudioHint,
            textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.colors.textTertiary)),
      );
    }
    if (hasEpisodes != footer || status == null) return const SizedBox.shrink();
    final feed = footer ? ref.watch(feedsProvider.select((f) => f[showId])) : null;
    if (footer && !(feed?.partial ?? false)) return const SizedBox.shrink();
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final style = context.text.bodyMedium?.copyWith(color: c.textTertiary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.page, vertical: Space.xxl),
      child: status == FeedLoad.loading
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.accent)),
                const SizedBox(width: 12),
                Flexible(child: Text(footer ? s.loadingOlder : s.loadingFeed, style: style)),
              ],
            )
          : Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(status == FeedLoad.recentOnly ? s.recentOnly(feed!.episodes.length) : s.errorOffline,
                    style: style),
                TextButton(
                  onPressed: () {
                    final url = showById(showId).feedUrl;
                    if (url != null) ref.read(feedLoadProvider.notifier).load(url);
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.accent),
                  child: Text(s.retry),
                ),
              ],
            ),
    );
  }
}
