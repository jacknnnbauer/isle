import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
import '../../state/discover.dart';
import '../../platform.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../state/tones.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/block_shapes.dart';
import '../../widgets/chart_row.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/play_actions.dart';
import '../../widgets/scroll_hide_dock.dart';
import '../../widgets/topic_grid.dart';
import '../rich/rich_home.dart' show CategoryShows, ChartsPlaceholder;

/// 色块贴着屏幕边，比正文多出 8。
const _edge = 12.0;
const _gap = 8.0;

/// 「色块」外观的首页。内容和 [RichHomePage] 相同，换了版式。
class BlockHomePage extends ConsumerStatefulWidget {
  const BlockHomePage({super.key});

  @override
  ConsumerState<BlockHomePage> createState() => _BlockHomePageState();
}

class _BlockHomePageState extends ConsumerState<BlockHomePage> {
  int _chip = 0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openTopic(int topic) {
    setState(() => _chip = topic + 1);
    _scroll.animateTo(0, duration: Motion.sheet, curve: Motion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final d = ref.watch(discoverProvider);
    final hasEpisode = ref.watch(playerProvider.select((p) => p.episode != null));
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final hour = DateTime.now().hour;
    final greeting = hour >= 5 && hour < 11
        ? s.greetMorning
        : hour >= 11 && hour < 18
            ? s.greetDay
            : s.greetNight;

    return ScrollHideDock(
      child: RefreshIndicator(
        color: c.accent,
        edgeOffset: top,
        onRefresh: () => Future.wait([
          refreshFeeds(context, ref),
          ref.read(discoverProvider.notifier).refresh(),
          if (_chip > 0) ref.refresh(categoryShowsProvider(_chip - 1).future).then((_) {}, onError: (_) {}),
        ]),
        child: ListView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(0, top + 12, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 0, 14, 0),
              child: Row(
                children: [
                  Expanded(
                      child: Text(
                          isWide(context)
                              ? greeting.replaceAll('\n', s.localeName.startsWith('en') ? ' ' : '')
                              : greeting,
                          style: blockText(40, color: c.textPrimary, height: 1.08))),
                  // 电脑版外框里已经有搜索。
                  if (!isDesktop)
                    Semantics(
                      button: true,
                      label: s.search,
                      child: Clickable(
                        onTap: () => context.push('/search'),
                        child: Flower(
                          size: 68,
                          petals: 8,
                          depth: 0.09,
                          color: BlockTone.lilac.of(context),
                          child: const Icon(Icons.search_rounded, size: 28, color: kInk),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: Space.minTap,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                itemCount: s.categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => BlockChip(
                  label: s.categories[i],
                  selected: _chip == i,
                  onTap: () => setState(() => _chip = i),
                ),
              ),
            ),
            if (hasEpisode && !isDesktop) ...[
              const SizedBox(height: 14),
              const Padding(padding: EdgeInsets.symmetric(horizontal: _edge), child: _ContinueBlock()),
            ],
            if (_chip == 0) ...[
              if (d.recommended.isNotEmpty) ...[
                const SizedBox(height: 28),
                SectionHeader(title: s.forYou, action: s.seeAll, onAction: () => context.push('/foryou')),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _edge),
                  child: ShowMosaic(
                    shows: d.recommended.take(MediaQuery.sizeOf(context).width >= 1000 ? 9 : 6).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              SectionHeader(title: s.editorsPick),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _edge),
                child: _PickBlock(shows: d.picks),
              ),
              const SizedBox(height: 28),
              SectionHeader(title: s.charts, action: s.fullCharts, onAction: () => context.push('/charts')),
              if (isWide(context))
                for (var i = 0; i < d.charts.length; i += 2)
                  Row(children: [
                    Expanded(child: ChartRow(rank: i + 1, show: d.charts[i])),
                    Expanded(
                      child: i + 1 < d.charts.length
                          ? ChartRow(rank: i + 2, show: d.charts[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ])
              else
                for (var i = 0; i < d.charts.length; i++) ChartRow(rank: i + 1, show: d.charts[i]),
              if (d.charts.isEmpty) ChartsPlaceholder(status: d.chartsStatus),
              const SizedBox(height: 28),
              SectionHeader(title: s.browseCategories),
              const SizedBox(height: 10),
              TopicGrid(onTap: _openTopic),
            ] else ...[
              const SizedBox(height: 28),
              SectionHeader(title: s.topInCategory(s.categories[_chip])),
              CategoryShows(topic: _chip - 1),
            ],
          ],
        ),
      ),
    );
  }
}

/// 接着听：首页最大的一块，颜色是这档节目的颜色。点卡片看单集，播放键就地播放 / 暂停。
class _ContinueBlock extends ConsumerWidget {
  const _ContinueBlock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final ep = np.episode!;
    final show = showById(ep.showId);
    final tone = toneOf(ref, show);
    return Clickable(
      hover: Hover.lift,
      onTap: () => openEpisode(context, ep.id),
      child: Container(
        // 系统字号调大时跟着变高，标题不压到进度线。
        height: 100 + MediaQuery.textScalerOf(context).scale(108),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
        child: Stack(
          children: [
            Positioned(right: -34, top: -34, child: Flower.clover(size: 150, color: tone.partner.of(context))),
            Positioned(
              right: 16,
              top: 16,
              child: Transform.rotate(angle: 0.1, child: Cover(show: show, size: 64, radius: 20)),
            ),
            Positioned(
              left: 18,
              right: 104,
              top: 17,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(show.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(ep.fullTitle,
                      maxLines: 3, overflow: TextOverflow.ellipsis, style: blockText(23, color: tone.on, height: 1.18)),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 108,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WavyLine(
                    value: np.progress,
                    playing: np.playing,
                    color: tone.button(context),
                    track: tone.on.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 3),
                  Text(np.remaining.inMinutes < 1 ? s.played : s.remaining(np.remaining.inMinutes),
                      style: context.text.bodySmall?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Positioned(
              right: 14,
              bottom: 14,
              child: MorphPlayButton(
                width: 80,
                playing: np.playing,
                buffering: np.buffering,
                label: np.playing ? s.pause : s.play,
                color: tone.button(context),
                iconColor: tone.onButton,
                onTap: ref.read(playerProvider.notifier).toggle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 推荐：每三档节目拼成一组，一大两小，大的左右交替。
class ShowMosaic extends StatelessWidget {
  const ShowMosaic({super.key, required this.shows});
  final List<Show> shows;

  static const _small = 118.0;
  static const _big = _small * 2 + _gap;

  @override
  Widget build(BuildContext context) {
    final groups = [
      for (var i = 0; i < shows.length; i += 3) shows.sublist(i, (i + 3).clamp(0, shows.length)),
    ];
    // 宽窗口一行放两到三组。
    final width = MediaQuery.sizeOf(context).width;
    final perRow = width >= 1000 ? 3 : (isWide(context) ? 2 : 1);
    return Column(
      children: [
        for (var g = 0; g < groups.length; g += perRow) ...[
          if (g > 0) const SizedBox(height: _gap),
          Row(
            children: [
              for (var i = g; i < g + perRow && i < groups.length; i++) ...[
                if (i > g) const SizedBox(width: _gap),
                Expanded(
                  child: _group(groups[i], bigFirst: perRow > 1 || i.isEven, tall: i > g),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  /// [tall]：旁边有完整的一组，不满三档时也做成一样高。
  Widget _group(List<Show> shows, {required bool bigFirst, bool tall = false}) {
    // 最后一组不满三档：并排放小块，不留空洞。
    if (shows.length < 3) {
      return Row(children: [
        for (var i = 0; i < shows.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(child: _ShowBlock(show: shows[i], height: tall ? _big : _small)),
        ],
      ]);
    }
    final parts = [
      Expanded(child: _ShowBlock(show: shows[0], height: _big)),
      Expanded(
        child: Column(children: [
          _ShowBlock(show: shows[1], height: _small),
          const SizedBox(height: _gap),
          _ShowBlock(show: shows[2], height: _small),
        ]),
      ),
    ];
    return Row(children: [
      bigFirst ? parts[0] : parts[1],
      const SizedBox(width: _gap),
      bigFirst ? parts[1] : parts[0],
    ]);
  }
}

class _ShowBlock extends ConsumerWidget {
  const _ShowBlock({required this.show, required this.height});
  final Show show;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = toneOf(ref, show);
    final big = height > 150;
    return Semantics(
      button: true,
      child: Clickable(
        onTap: () => openAnyShow(context, ref, show),
        child: Container(
          width: double.infinity,
          height: height,
          padding: EdgeInsets.all(big ? 16 : 14),
          decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(show.title,
                  maxLines: big ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: blockText(big ? 24 : 18, color: tone.on, height: 1.15)),
              if (big && show.meta.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(show.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
              ],
              // 封面占剩下的高度：节目名长、字号大时封面变小，不压字。
              Expanded(
                child: LayoutBuilder(builder: (_, box) {
                  final size = math.min(big ? 108.0 : 46.0, box.maxHeight - 6);
                  if (size < 20) return const SizedBox.shrink();
                  return Align(
                    alignment: Alignment.bottomRight,
                    child: Cover(show: show, size: size, radius: size * (big ? 0.28 : 0.33)),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 编辑精选：整块点了进合集，播放键直接开始听。
class _PickBlock extends ConsumerWidget {
  const _PickBlock({required this.shows});
  final List<Show> shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final color = BlockTone.lilac.of(context);
    return Semantics(
      button: true,
      child: Clickable(
        hover: Hover.lift,
        onTap: () => context.push('/collection'),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.dock)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.pickTitle, style: blockText(25, color: kInk, height: 1.18)),
              const SizedBox(height: 8),
              Text(s.pickBody, style: context.text.labelLarge?.copyWith(color: kInk, fontWeight: FontWeight.w500)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: Stack(
                        children: [
                          for (var i = 0; i < shows.length; i++)
                            Positioned(
                              left: 42.0 * i,
                              child: DecoratedBox(
                                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: Cover(show: shows[i], size: 52, radius: 17),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  MorphPlayButton(
                    width: 72,
                    height: 56,
                    iconSize: 30,
                    playing: false,
                    label: s.playCollection,
                    color: kInk,
                    iconColor: Colors.white,
                    onTap: () => playCollection(context, ref, shows),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
