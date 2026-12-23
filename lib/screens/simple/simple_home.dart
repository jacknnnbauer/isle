import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/library.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/episode_row.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/scroll_hide_dock.dart';

/// 简洁模式首页：只有订阅节目的最新单集；没有订阅时是空状态。
class SimpleHomePage extends ConsumerWidget {
  const SimpleHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final subs = ref.watch(subscriptionsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final eps = ref.watch(episodesProvider).where((e) => subs.contains(e.showId)).toList();

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Space.pageSimple, 12, 12, 0),
      child: Row(
        children: [
          Expanded(child: Text(s.listen, style: context.text.headlineMedium)),
          TapIcon(icon: Icons.search_rounded, label: s.search, onTap: () => context.push('/search')),
          TapIcon(icon: Icons.add_rounded, label: s.addByRssLink, onTap: () => showAddFeedDialog(context, ref)),
        ],
      ),
    );

    return ColoredBox(
      color: c.bgSimple,
      child: eps.isEmpty
          ? Column(
              children: [
                SizedBox(height: top),
                header,
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s.emptyHomeTitle, style: context.text.titleSmall),
                        const SizedBox(height: 6),
                        Text(s.emptyHomeBody,
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                        const SizedBox(height: 28),
                        GestureDetector(
                          onTap: () => context.push('/search'),
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(color: c.segmentTrack, borderRadius: BorderRadius.circular(14)),
                            child: Row(
                              children: [
                                Icon(Icons.search_rounded, color: c.textPrimary),
                                const SizedBox(width: 10),
                                Text(s.searchHintSimple,
                                    style: context.text.bodyLarge?.copyWith(color: c.textTertiary)),
                              ],
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => showFeedSheet(context, ref, includeExport: false),
                          style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.textPrimary),
                          child: Text(s.addByRss, style: context.text.labelLarge),
                        ),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ScrollHideDock(
              child: RefreshIndicator(
                color: c.textPrimary,
                edgeOffset: top,
                onRefresh: () => refreshFeeds(context, ref),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(0, top, 0, 120),
                  children: [
                    header,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Space.pageSimple, 24, Space.pageSimple, 0),
                      child: Text(s.latest,
                          style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600)),
                    ),
                    // 逐行放进 ListView（按需构建），订阅多了会有上千集。
                    for (final e in eps)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.pageSimple),
                        child: SimpleEpisodeRow(
                          episode: e,
                          showName: showById(e.showId).title,
                          onOpen: () => openEpisode(context, e.id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
