import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/feeds.dart';
import '../../state/library.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/episode_row.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/feed_load_status.dart';
import '../../widgets/item_actions.dart';
import '../../widgets/scroll_hide_dock.dart';
import '../../widgets/tabs.dart';

/// 丰富模式节目详情。铃铛在右上角，与分享、更多同一排。
class RichShowPage extends ConsumerStatefulWidget {
  const RichShowPage({super.key, required this.showId});
  final String showId;

  @override
  ConsumerState<RichShowPage> createState() => _RichShowPageState();
}

class _RichShowPageState extends ConsumerState<RichShowPage> {
  bool _bell = false;
  int _tab = 0;

  /// 上一次切换 Tab 的方向（1 往右，-1 往左）和时间：只在刚切换的那一下做进场动画，滚动时新出现的行不动。
  int _direction = 1;
  DateTime _switchedAt = DateTime(0);
  bool _oldestFirst = false;
  bool _unplayedOnly = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final subs = ref.watch(subscriptionsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final show = showById(widget.showId);
    final eps = ref.watch(episodesProvider).ofShow(show.id);
    var listed = _unplayedOnly ? eps.where((e) => !e.done).toList() : eps;
    if (_oldestFirst) listed = listed.reversed.toList();
    final subscribed = subs.contains(show.id);
    final heroBg = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1F1B18) : const Color(0xFFEFEAE2);
    final glassBtn = c.surface.withAlpha(210);

    return Scaffold(
      body: Stack(
        children: [
          ScrollHideDock(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 120),
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(Space.page, top + 54, Space.page, 24),
                  decoration: BoxDecoration(
                    color: heroBg,
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
                  ),
                  child: Column(
                    children: [
                      Cover(show: show, size: 196, radius: 28, showTitle: true, shadow: true),
                      const SizedBox(height: 20),
                      Text(show.title, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(show.author,
                          style: context.text.bodyMedium?.copyWith(color: c.accentText, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text([show.meta, s.episodeCount(show.episodeCount)].where((x) => x.isNotEmpty).join(' · '),
                          style: context.text.bodySmall?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w400)),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 1,
                            child: PillButton(
                              label: subscribed ? s.subscribed : s.subscribe,
                              icon: subscribed ? Icons.check_rounded : Icons.add_rounded,
                              kind: subscribed ? PillKind.outline : PillKind.accent,
                              expand: true,
                              onTap: () => toggleSubscribeAny(context, ref, show),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 1,
                            child: PillButton(
                              label: s.latestEpisode,
                              icon: Icons.play_arrow_rounded,
                              kind: PillKind.dark,
                              expand: true,
                              onTap: eps.isEmpty
                                  ? null
                                  : () {
                                      ref.read(playerProvider.notifier).play(eps.first);
                                      context.push('/player');
                                    },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.s),
                // 单集 / 关于 / 相似节目：等宽三栏，下划线弹性滑到选中项，内容按方向滑入。
                ShowTabs(
                  index: _tab,
                  labels: [s.episodes, s.about, s.similarShows],
                  onChanged: (i) => setState(() {
                    _direction = i > _tab ? 1 : -1;
                    _tab = i;
                    _switchedAt = DateTime.now();
                  }),
                ),
                if (_tab == 0) ...[
                  TabEnter(
                    key: ValueKey('filters-$_tab'),
                    direction: _direction,
                    animate: DateTime.now().difference(_switchedAt) < const Duration(milliseconds: 400),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Space.page, Space.m, Space.page, Space.xs),
                      child: Row(
                        children: [
                          MiniSegment(
                            labels: [s.categoryAll, s.filterUnplayed],
                            index: _unplayedOnly ? 1 : 0,
                            onChanged: (i) => setState(() => _unplayedOnly = i == 1),
                          ),
                          const Spacer(),
                          _SortButton(
                            label: _oldestFirst ? s.sortOldest : s.sortNewest,
                            onTap: () => setState(() => _oldestFirst = !_oldestFirst),
                          ),
                        ],
                      ),
                    ),
                  ),
                  FeedLoadStatus(showId: show.id, hasEpisodes: eps.isNotEmpty),
                  // 逐行放进 ListView（按需构建），不要包进 Column：大节目有上千集。
                  for (final e in listed)
                    TabEnter(
                      key: ValueKey('ep-$_tab-${e.id}'),
                      direction: _direction,
                      animate: DateTime.now().difference(_switchedAt) < const Duration(milliseconds: 400),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.page),
                        child: EpisodeRow(episode: e),
                      ),
                    ),
                  FeedLoadStatus(showId: show.id, hasEpisodes: eps.isNotEmpty, footer: true),
                ] else if (_tab == 1)
                  TabEnter(
                    key: ValueKey('about-$_tab'),
                    direction: _direction,
                    animate: DateTime.now().difference(_switchedAt) < const Duration(milliseconds: 400),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Space.page, Space.l, Space.page, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (show.author.isNotEmpty)
                            Text(show.author, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            [show.meta, if (show.episodeCount > 0) s.episodeCount(show.episodeCount)]
                                .where((x) => x.isNotEmpty)
                                .join(' · '),
                            style: context.text.bodySmall?.copyWith(color: c.textTertiary),
                          ),
                          const SizedBox(height: Space.l),
                          SelectableText(
                            show.description,
                            style: context.text.bodyMedium?.copyWith(color: c.textSecondary, height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  TabEnter(
                    key: ValueKey('similar-$_tab'),
                    direction: _direction,
                    animate: DateTime.now().difference(_switchedAt) < const Duration(milliseconds: 400),
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.l),
                      child: SizedBox(
                        height: 150,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: Space.page),
                          children: [
                            for (final other in ref.watch(showsProvider).where((x) => x.id != show.id))
                              Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: GestureDetector(
                                  onTap: () => openShow(context, other.id),
                                  child: SizedBox(
                                    width: 112,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Cover(show: other, size: 112, radius: 18),
                                        const SizedBox(height: Space.s),
                                        Text(other.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // 顶部按钮行跟底栏一起：往下滑时向上收起，回滑时出现（同一个 dockVisibleProvider）。
          Positioned(
            top: top + 4,
            left: 12,
            right: 12,
            child: HideOnScroll(
              child: Row(
                children: [
                  TapIcon(
                      icon: Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      label: s.back,
                      background: glassBtn,
                      onTap: () => context.pop()),
                  const Spacer(),
                  TapIcon(
                    icon: _bell ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                    label: s.notify,
                    size: 22,
                    color: _bell ? c.accent : c.textPrimary,
                    background: glassBtn,
                    onTap: () => setState(() => _bell = !_bell),
                  ),
                  const SizedBox(width: 8),
                  TapIcon(
                      icon: Icons.ios_share_rounded,
                      size: 21,
                      label: s.share,
                      background: glassBtn,
                      onTap: () => shareShow(show)),
                  const SizedBox(width: 8),
                  TapIcon(
                      icon: Icons.more_horiz_rounded,
                      label: s.more,
                      background: glassBtn,
                      onTap: () => showShowActions(context, ref, show)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 排序按钮：图标 + 「最新 / 最早」，点了切换。
class _SortButton extends StatelessWidget {
  const _SortButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: Space.minTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert_rounded, size: 18, color: c.textSecondary),
              const SizedBox(width: 4),
              BumpText(label,
                  style: context.text.labelLarge?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
