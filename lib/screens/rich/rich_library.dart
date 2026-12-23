import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
import '../../download/downloader.dart';
import '../../state/downloads.dart';
import '../../state/feeds.dart';
import '../../state/library.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/block_shapes.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/download_button.dart';
import '../../widgets/action_sheet.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/play_actions.dart';
import '../../widgets/scroll_hide_dock.dart';
import '../../widgets/show_wallet.dart';
import '../../state/tones.dart';

/// 丰富模式资料库：订阅 / 下载 / 历史 / 播放列表。
class RichLibraryPage extends ConsumerStatefulWidget {
  const RichLibraryPage({super.key});

  @override
  ConsumerState<RichLibraryPage> createState() => _RichLibraryPageState();
}

class _RichLibraryPageState extends ConsumerState<RichLibraryPage> {
  static const _tabCount = 3;
  int _tab = 0;

  /// 上一次切换的方向：1 往右（新内容从右边进来），-1 往左。
  int _direction = 1;

  void _goTo(int i) {
    if (i == _tab || i < 0 || i >= _tabCount) return;
    setState(() {
      _direction = i > _tab ? 1 : -1;
      _tab = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final top = MediaQuery.paddingOf(context).top;
    return ScrollHideDock(
      child: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, top + 12, Space.page, 120),
        children: [
          Row(
            children: [
              Expanded(child: Text(s.library, style: context.text.headlineLarge)),
              TapIcon(icon: Icons.swap_vert_rounded, label: s.sort, onTap: () => _chooseSort(context, ref)),
              TapIcon(icon: Icons.add_rounded, label: s.add, onTap: () => showFeedSheet(context, ref)),
            ],
          ),
          const SizedBox(height: 14),
          Segmented(
            labels: [s.tabSubscriptions, s.tabDownloads, s.tabHistory],
            index: _tab,
            onChanged: _goTo,
          ),
          const SizedBox(height: 20),
          // 内容跟着选中块的方向横滑进出；在内容上左右轻扫也能切换。
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 300) _goTo(_tab + (v < 0 ? 1 : -1));
            },
            child: AnimatedSwitcher(
              duration: Motion.dock,
              switchInCurve: Motion.curve,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, if (current != null) current],
              ),
              transitionBuilder: (child, animation) {
                final incoming = child.key == ValueKey(_tab);
                // 进来的从切换方向那侧滑入；出去的往反方向滑走（出去时动画倒放，所以起点取反方向）。
                final from = Offset(0.25 * _direction * (incoming ? 1 : -1), 0);
                return ClipRect(
                  child: SlideTransition(
                    position: Tween(begin: from, end: Offset.zero).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  0 => const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [_UpNext(), _Subscriptions()],
                    ),
                  1 => const _Downloads(),
                  _ => const _History(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 订阅节目的排序方式（记在本机）。
void _chooseSort(BuildContext context, WidgetRef ref) {
  final s = ref.read(stringsProvider);
  final current = ref.read(librarySortProvider);
  final ctrl = ref.read(librarySortProvider.notifier);
  showActionSheet(context, title: s.sort, actions: [
    for (final (sort, icon, label) in [
      (LibrarySort.recent, Icons.schedule_rounded, s.sortRecent),
      (LibrarySort.title, Icons.sort_by_alpha_rounded, s.sortTitle),
      (LibrarySort.unplayed, Icons.mark_email_unread_outlined, s.sortUnplayed),
    ])
      SheetAction(icon: icon, label: label, selected: current == sort, onTap: () => ctrl.set(sort)),
  ]);
}

/// 未播单集：还没开始听的。
List<Episode> _unplayed(List<Episode> all, String showId) =>
    all.ofShow(showId).where((e) => e.listened == Duration.zero).toList();

void _playAndOpen(BuildContext context, WidgetRef ref, Episode e) {
  ref.read(playerProvider.notifier).play(e);
  context.push('/player');
}

class _Subscriptions extends ConsumerWidget {
  const _Subscriptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs = ref.watch(subscriptionsProvider);
    final all = ref.watch(episodesProvider);
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final shows = sortShows(
      ref.watch(showsProvider).where((x) => subs.contains(x.id)).toList(),
      all,
      ref.watch(librarySortProvider),
    );
    if (shows.isEmpty) return _Empty(title: s.emptyHomeTitle, body: s.emptyHomeBody, action: s.goDiscover);
    final unplayed = {for (final show in shows) show.id: _unplayed(all, show.id)};
    final total = unplayed.values.fold<int>(0, (n, l) => n + l.length);
    // 所有订阅节目的未播单集按发布时间排，最新的在前；示例单集没有日期，排在后面。
    final latest = ([for (final l in unplayed.values) ...l]
          ..sort((a, b) => (b.published ?? DateTime(0)).compareTo(a.published ?? DateTime(0))))
        .take(3)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.showsSummary(shows.length, total),
            style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
        const SizedBox(height: Space.m),
        if (c.block)
          ShowWallet(shows: shows, episodes: all, unplayed: {for (final e in unplayed.entries) e.key: e.value.length})
        else
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (final show in shows)
                GestureDetector(
                  onTap: () => openShow(context, show.id),
                  child: Stack(
                    children: [
                      LayoutBuilder(
                        builder: (_, box) => Cover(show: show, size: box.maxWidth, radius: 18, showTitle: true),
                      ),
                      if (unplayed[show.id]!.isNotEmpty)
                        Positioned(top: 8, right: 8, child: _CountBadge(count: unplayed[show.id]!.length)),
                    ],
                  ),
                ),
            ],
          ),
        if (latest.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(s.recentlyUpdated, style: context.text.titleMedium),
          const SizedBox(height: Space.xs),
          for (final e in latest)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openEpisode(context, e.id),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Space.m),
                decoration: c.block ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
                child: Row(
                  children: [
                    Cover(show: showById(e.showId), size: 52, radius: c.block ? 17 : 12),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${showById(e.showId).title} · ${e.dateLabel}',
                              style:
                                  context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                          const SizedBox(height: 2),
                          Text(e.fullTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    PlayCircleButton(
                        label: s.play,
                        tone: c.block ? toneOf(ref, showById(e.showId)) : null,
                        onTap: () => _playAndOpen(context, ref, e)),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// 封面右上角的未播数量角标，外圈用页面底色隔开。
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.accent,
        borderRadius: BorderRadius.circular(11),
        boxShadow: [BoxShadow(color: c.bg, spreadRadius: 2)],
      ),
      child: Text('$count',
          style: context.text.bodySmall?.copyWith(color: c.onAccent, fontWeight: FontWeight.w800, height: 1)),
    );
  }
}

class _Downloads extends ConsumerWidget {
  const _Downloads();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final records = ref.watch(downloadsProvider);
    final byId = {for (final e in ref.watch(episodesProvider)) e.id: e};
    // 下载中的排前面，已完成的按完成时间新的在前。
    final items = [
      for (final r in records.values)
        if (byId[r.meta.episodeId] case final e?) (e, r),
    ]..sort((a, b) {
        if (a.$2.done != b.$2.done) return a.$2.done ? 1 : -1;
        return (b.$2.at ?? DateTime(0)).compareTo(a.$2.at ?? DateTime(0));
      });
    final used = records.values.where((r) => r.done).fold<int>(0, (n, r) => n + (r.bytes ?? 0));
    final doneCount = records.values.where((r) => r.done).length;
    final auto = ref.watch(settingsProvider.select((x) => x.autoDownload));

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(Space.l),
          decoration: BoxDecoration(
              color: c.block ? BlockTone.sky.of(context) : c.surface,
              borderRadius: BorderRadius.circular(c.block ? Radii.dock : Radii.cover)),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.storageUsed(formatBytes(used)),
                        style: c.block
                            ? blockText(20, color: kInk)
                            : context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  Text(s.episodeCount(doneCount),
                      style: context.text.labelLarge?.copyWith(
                          color: c.block ? BlockTone.sky.onSoft : c.textTertiary, fontWeight: FontWeight.w400)),
                ],
              ),
              const SizedBox(height: Space.m),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.autoDownload,
                            style: context.text.bodyMedium
                                ?.copyWith(color: c.block ? kInk : null, fontWeight: FontWeight.w600)),
                        Text(s.autoDownloadSub,
                            style: context.text.bodySmall?.copyWith(
                                color: c.block ? BlockTone.sky.onSoft : c.textTertiary, fontWeight: FontWeight.w400)),
                      ],
                    ),
                  ),
                  AppSwitch(
                    value: auto,
                    label: s.autoDownload,
                    onTone: c.block,
                    onChanged: ref.read(settingsProvider.notifier).setAutoDownload,
                  ),
                ],
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          _Empty(title: s.emptyDownloadsTitle, body: s.emptyDownloadsBody, action: s.goDiscover)
        else
          for (final (e, r) in items)
            Container(
              padding: const EdgeInsets.symmetric(vertical: Space.m),
              decoration: c.block ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
              child: Row(
                children: [
                  Cover(show: showById(e.showId), size: 52, radius: c.block ? 17 : 12),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => openEpisode(context, e.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.fullTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          if (r.done)
                            Row(
                              children: [
                                Icon(Icons.check_rounded, size: 14, color: c.accent),
                                const SizedBox(width: Space.xs),
                                Expanded(
                                  child: Text(
                                    [showById(e.showId).title, if (r.bytes != null) formatBytes(r.bytes!)].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodySmall
                                        ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400),
                                  ),
                                ),
                              ],
                            )
                          else if (r.status == DlStatus.failed)
                            Text(s.downloadFailed,
                                style: context.text.bodySmall?.copyWith(color: c.danger, fontWeight: FontWeight.w400))
                          else
                            Padding(
                              padding: const EdgeInsets.only(top: 6, right: Space.m),
                              child: LinearProgressIndicator(
                                value: r.progress,
                                minHeight: 4,
                                color: c.accent,
                                backgroundColor: c.segmentTrack,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  PlayCircleButton(
                      label: s.play,
                      tone: c.block ? toneOf(ref, showById(e.showId)) : null,
                      onTap: () => _playAndOpen(context, ref, e)),
                  // 已下载：点了确认删除；下载中：点了取消；失败：点了重试。
                  DownloadButton(episode: e),
                ],
              ),
            ),
      ],
    );
  }
}

class _History extends ConsumerWidget {
  const _History();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    // 有本地记录的按最近收听排在前面，其余（示例数据）保持原顺序。
    final played = ref.watch(episodesProvider).where((e) => e.playedOn != null).toList()
      ..sort((a, b) => (b.playedAt?.millisecondsSinceEpoch ?? 0).compareTo(a.playedAt?.millisecondsSinceEpoch ?? 0));
    if (played.isEmpty) {
      return _Empty(
          title: s.emptyHistoryTitle, body: s.emptyHistoryBody, action: s.goDiscover, icon: Icons.history_rounded);
    }
    // 按收听日期分组，保持数据里的先后顺序。
    final days = <String>[];
    for (final e in played) {
      if (!days.contains(e.playedOn)) days.add(e.playedOn!);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final day in days) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.xs, bottom: Space.xs),
            child: Text(day,
                style: context.text.bodySmall
                    ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: Space.m),
            padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.xs),
            decoration: BoxDecoration(
                color: c.surface, borderRadius: BorderRadius.circular(c.block ? Radii.dock : Radii.cover)),
            child: Column(
              children: [
                for (final e in played.where((x) => x.playedOn == day))
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openEpisode(context, e.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.m),
                      child: Row(
                        children: [
                          Cover(show: showById(e.showId), size: 48, radius: c.block ? 17 : 12),
                          const SizedBox(width: Space.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.fullTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: e.listened.inSeconds / e.duration.inSeconds,
                                        minHeight: 4,
                                        color: c.accent,
                                        backgroundColor: c.segmentTrack,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: Space.s),
                                    Text(e.done ? s.played : s.remaining(e.remaining.inMinutes),
                                        style: context.text.bodySmall
                                            ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Space.s),
                          PlayCircleButton(
                              label: s.play,
                              tone: c.block ? toneOf(ref, showById(e.showId)) : null,
                              onTap: () => _playAndOpen(context, ref, e)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// 待播队列：播完当前这集后按顺序接着放；可单条移出。
class _UpNext extends ConsumerWidget {
  const _UpNext();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final byId = {for (final e in ref.watch(episodesProvider)) e.id: e};
    final queue = [
      for (final id in ref.watch(queueProvider))
        if (byId[id] case final e?) e,
    ];
    // 队列为空时整块不显示（平时看不到，用「加入待播」排了才出现）。
    if (queue.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.upNext, style: context.text.titleMedium),
          const SizedBox(height: Space.xs),
          for (final e in queue)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openEpisode(context, e.id),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Space.m),
                decoration: c.block ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
                child: Row(
                  children: [
                    Cover(show: showById(e.showId), size: 48, radius: c.block ? 17 : 12),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(showById(e.showId).title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                          const SizedBox(height: 2),
                          Text(e.fullTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    TapIcon(
                      icon: Icons.close_rounded,
                      label: s.removeFromQueue,
                      size: 20,
                      color: c.textTertiary,
                      onTap: () => ref.read(queueProvider.notifier).remove(e.id),
                    ),
                    PlayCircleButton(
                        label: s.play,
                        tone: c.block ? toneOf(ref, showById(e.showId)) : null,
                        onTap: () => _playAndOpen(context, ref, e)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body, this.action, this.icon});
  final String title;
  final String body;
  final String? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          if (c.block)
            Flower(
              size: 132,
              petals: 8,
              depth: 0.09,
              color: BlockTone.sun.of(context),
              child: Icon(icon ?? Icons.podcasts_rounded, size: 46, color: kInk),
            )
          else
            Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(color: Color(0xFFEFEAE2), shape: BoxShape.circle),
              child: Icon(icon ?? Icons.download_rounded, size: 40, color: c.accent),
            ),
          const SizedBox(height: 24),
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
          if (action != null) ...[
            const SizedBox(height: 24),
            PillButton(label: action!, onTap: () => context.go('/')),
          ],
        ],
      ),
    );
  }
}
