import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../state/discover.dart';
import '../../state/feeds.dart';
import '../../state/library.dart';
import '../../state/listen_log.dart';
import '../../state/settings.dart';
import '../../state/tones.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../screens/rich/rich_home.dart';
import '../../widgets/chart_row.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/feed_load_status.dart';
import '../../widgets/motion.dart';
import '../block/block_show.dart' show BlockEpisodeRow;

const _gap = 10.0;

/// 「一屏」布局的首页：订阅、单集、推荐、收听时长各占一块，不用切页。
class DesktopBoard extends ConsumerStatefulWidget {
  const DesktopBoard({super.key});

  @override
  ConsumerState<DesktopBoard> createState() => _DesktopBoardState();
}

class _DesktopBoardState extends ConsumerState<DesktopBoard> {
  /// 右边点中的节目；没点过就是第一个。
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(episodesProvider);
    final subs = ref.watch(subscriptionsProvider);
    final shows = sortShows(
      ref.watch(showsProvider).where((x) => subs.contains(x.id)).toList(),
      all,
      ref.watch(librarySortProvider),
    );
    final show = shows.where((x) => x.id == _picked).firstOrNull ?? shows.firstOrNull;
    return Scaffold(
      body: Padding(
        // 首页色块正好铺满标题栏下面，里面的列表不再各自留顶部。
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, right: _gap, bottom: _gap),
        child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 21,
                  child: Column(
                    children: [
                      Expanded(
                          flex: 13,
                          child: _Switch(
                              id: show?.id ?? '',
                              child: show == null ? const _Charts() : _Episodes(show: show, all: all))),
                      const SizedBox(height: _gap),
                      const Expanded(flex: 10, child: _Recommended()),
                    ],
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(
                  flex: 10,
                  child: Column(
                    children: [
                      Expanded(
                        child: _Wallet(
                          shows: shows,
                          all: all,
                          picked: show?.id,
                          onPick: (id) => setState(() => _picked = id),
                        ),
                      ),
                      const SizedBox(height: _gap),
                      const SizedBox(height: 168, child: _Hours()),
                    ],
                  ),
                ),
              ],
            )),
      ),
    );
  }
}

/// 点了另一档节目：新的一块浮上来盖住旧的。
class _Switch extends StatelessWidget {
  const _Switch({required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
        transitionBuilder: (child, animation) => RiseIn(animation: animation, child: child),
        child: KeyedSubtree(key: ValueKey(id), child: child),
      );
}

/// 一块：标题在左上，右上角的箭头进完整页面。
class _Tile extends StatelessWidget {
  const _Tile({required this.color, required this.on, required this.title, required this.child, this.onExpand});
  final Color color;
  final Color on;
  final String title;
  final Widget child;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.dock)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 10, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(23, color: on, height: 1.2)),
                  ),
                  if (onExpand != null)
                    TapIcon(icon: Icons.open_in_full_rounded, size: 18, label: title, color: on, onTap: onExpand)
                  else
                    const SizedBox(height: Space.minTap),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
}

class _Episodes extends ConsumerWidget {
  const _Episodes({required this.show, required this.all});
  final Show show;
  final List<Episode> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final tone = toneOf(ref, show);
    final eps = all.ofShow(show.id);
    return _Tile(
      color: c.surface,
      on: c.textPrimary,
      title: show.title,
      onExpand: () => openAnyShow(context, ref, show),
      child: ListView.builder(
        key: ValueKey(show.id),
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: eps.length + 1,
        itemBuilder: (_, i) => i == 0
            ? FeedLoadStatus(showId: show.id, hasEpisodes: eps.isNotEmpty)
            : BlockEpisodeRow(episode: eps[i - 1], tone: tone),
      ),
    );
  }
}

/// 还没有订阅时，单集那一块换成热门榜单。
class _Charts extends ConsumerWidget {
  const _Charts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final d = ref.watch(discoverProvider);
    final c = context.colors;
    return _Tile(
      color: c.surface,
      on: c.textPrimary,
      title: s.charts,
      onExpand: () => context.push('/charts'),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          for (final (i, show) in d.charts.indexed) ChartRow(rank: i + 1, show: show),
          if (d.charts.isEmpty) ChartsPlaceholder(status: d.chartsStatus),
        ],
      ),
    );
  }
}

class _Recommended extends ConsumerWidget {
  const _Recommended();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final d = ref.watch(discoverProvider);
    final shows = d.recommended.isNotEmpty ? d.recommended : d.picks;
    return _Tile(
      color: BlockTone.lilac.of(context),
      on: kInk,
      title: s.forYou,
      onExpand: () => context.push('/foryou'),
      child: LayoutBuilder(builder: (context, box) {
        final size = (box.maxHeight - 46).clamp(60.0, 190.0);
        return ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: shows.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => Clickable(
            hover: Hover.lift,
            onTap: () => openAnyShow(context, ref, shows[i]),
            child: SizedBox(
              width: size,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Cover(show: shows[i], size: size, radius: 26),
                  const SizedBox(height: 6),
                  Text(shows[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge?.copyWith(color: kInk, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// 订阅的节目叠成一摞，点一张，左边换成它的单集。
class _Wallet extends ConsumerWidget {
  const _Wallet({required this.shows, required this.all, required this.picked, required this.onPick});
  final List<Show> shows;
  final List<Episode> all;
  final String? picked;
  final ValueChanged<String> onPick;

  static const _height = 74.0;
  static const _peek = 52.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    if (shows.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.dock)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.emptyHomeTitle, style: blockText(22, color: c.textPrimary)),
            const SizedBox(height: 8),
            Text(s.emptyHomeBody, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.dock),
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: shows.length,
        itemBuilder: (_, i) {
          final show = shows[i];
          final tone = toneOf(ref, show);
          final on = show.id == picked;
          final count = all.ofShow(show.id).where((e) => e.listened == Duration.zero).length;
          return Align(
            alignment: Alignment.topCenter,
            heightFactor: i == shows.length - 1 ? 1 : _peek / _height,
            child: Clickable(
              onTap: () => onPick(show.id),
              child: Container(
                height: _height,
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.fromLTRB(16, 9, 16, 0),
                decoration: BoxDecoration(
                  color: tone.of(context),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [BoxShadow(color: c.bg, spreadRadius: 2)],
                ),
                child: Row(
                  children: [
                    // 选中的封面从左边推出来。
                    SizedBox(
                      height: 34,
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 320),
                        curve: Motion.curve,
                        alignment: Alignment.centerRight,
                        child: on
                            ? Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Cover(show: show, size: 34, radius: 11),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    Expanded(
                      child: Text(show.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(18, color: tone.on)),
                    ),
                    if (count > 0)
                      Text('$count',
                          style: context.text.labelLarge?.copyWith(color: tone.on, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 今年听了多久，下面是最近七天。点了进「我的」。
class _Hours extends ConsumerWidget {
  const _Hours();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final hours = ref.watch(listenLogProvider.select((l) => l.hours));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = List.filled(7, 0.0);
    var year = 0.0;
    for (final e in hours.entries) {
      final (at, _) = ListenLog.parseKey(e.key);
      if (at.year == now.year) year += e.value;
      // 按日历日算，夏令时那天不会差一天。
      final ago =
          DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
      if (ago >= 0 && ago < 7) week[6 - ago] += e.value;
    }
    final top = week.fold(1.0, (a, b) => a > b ? a : b);
    final days = MaterialLocalizations.of(context).narrowWeekdays;
    return _Tile(
      color: BlockTone.sun.of(context),
      on: kInk,
      title: year < 3600 ? s.listenedMinutes((year / 60).round()) : s.listenedHours((year / 3600).round()),
      onExpand: () => context.go('/me'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        // 柱子从左到右依次长起来。
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.12, end: (week[i] / top).clamp(0.12, 1.0)),
                          duration: Duration(milliseconds: 420 + 70 * i),
                          curve: Motion.curve,
                          builder: (_, h, child) => FractionallySizedBox(heightFactor: h, child: child),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: week[i] > 0 ? kInk : kInk.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(days[DateTime(now.year, now.month, now.day - 6 + i).weekday % 7],
                        style: context.text.bodySmall
                            ?.copyWith(color: kInk, fontSize: 11, height: 1.2, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
