import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/library.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/episode_row.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/feed_load_status.dart';
import '../../widgets/item_actions.dart';
import '../../widgets/scroll_hide_dock.dart';

/// 简洁模式节目详情：小封面、两行简介、一个订阅按钮、单集列表。
class SimpleShowPage extends ConsumerWidget {
  const SimpleShowPage({super.key, required this.showId});
  final String showId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final subs = ref.watch(subscriptionsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final show = showById(showId);
    final on = subs.contains(show.id);

    return Scaffold(
      backgroundColor: c.bgSimple,
      body: ScrollHideDock(
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, top, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  TapIcon(icon: Icons.arrow_back_ios_new_rounded, size: 20, label: s.back, onTap: () => context.pop()),
                  const Spacer(),
                  TapIcon(
                      icon: Icons.more_horiz_rounded, label: s.more, onTap: () => showShowActions(context, ref, show)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.pageSimple, 16, Space.pageSimple, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Cover(show: show, size: 80, radius: 16),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(show.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                            Text(show.author,
                                style: context.text.labelLarge
                                    ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(show.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
                  const SizedBox(height: 16),
                  PillButton(
                    label: on ? s.subscribed : s.subscribe,
                    kind: on ? PillKind.outline : PillKind.dark,
                    height: 44,
                    radius: 22,
                    onTap: () => toggleSubscribeAny(context, ref, show),
                  ),
                  const SizedBox(height: 28),
                  Text(s.allEpisodes,
                      style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            FeedLoadStatus(showId: show.id, hasEpisodes: ref.watch(episodesProvider).ofShow(show.id).isNotEmpty),
            // 逐行放进 ListView（按需构建），不要包进 Column：大节目有上千集。
            for (final e in ref.watch(episodesProvider).ofShow(show.id))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.pageSimple),
                child: SimpleEpisodeRow(episode: e),
              ),
            FeedLoadStatus(
                showId: show.id, hasEpisodes: ref.watch(episodesProvider).ofShow(show.id).isNotEmpty, footer: true),
          ],
        ),
      ),
    );
  }
}
