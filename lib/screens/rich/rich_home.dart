import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
import '../../state/discover.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/chart_row.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/play_actions.dart';
import '../../widgets/scroll_hide_dock.dart';
import '../../widgets/topic_grid.dart';

/// 丰富模式首页 / 发现。
class RichHomePage extends ConsumerStatefulWidget {
  const RichHomePage({super.key});

  @override
  ConsumerState<RichHomePage> createState() => _RichHomePageState();
}

class _RichHomePageState extends ConsumerState<RichHomePage> {
  int _chip = 0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 底部「按话题浏览」点了：切到这个分类，并回到顶部看结果。
  void _openTopic(int topic) {
    setState(() => _chip = topic + 1);
    _scroll.animateTo(0, duration: Motion.sheet, curve: Motion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final d = ref.watch(discoverProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;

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
              padding: const EdgeInsets.symmetric(horizontal: Space.page),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.todayLabel(DateTime.now()),
                            style:
                                context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(s.discover, style: context.text.headlineLarge),
                      ],
                    ),
                  ),
                  // 搜索放在右上角（替代头像）。
                  Semantics(
                    button: true,
                    label: s.search,
                    child: GestureDetector(
                      onTap: () => context.push('/search'),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: c.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.divider),
                        ),
                        child: Icon(Icons.search_rounded, size: 22, color: c.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                itemCount: s.categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _CategoryChip(
                  label: s.categories[i],
                  selected: _chip == i,
                  onTap: () => setState(() => _chip = i),
                ),
              ),
            ),
            if (np.episode != null) ...[
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: _ContinueCard(),
              ),
            ],
            // 选了分类：只看这个分类的热门；「全部」才显示推荐、精选和总榜。
            if (_chip == 0) ...[
              const SizedBox(height: Space.section),
              SectionHeader(title: s.forYou, action: s.seeAll, onAction: () => context.push('/foryou')),
              SizedBox(
                height: 210,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Space.page),
                  itemCount: d.recommended.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final show = d.recommended[i];
                    return GestureDetector(
                      onTap: () => openAnyShow(context, ref, show),
                      child: SizedBox(
                        width: 148,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Cover(show: show, size: 148, showTitle: true, radius: Radii.cover),
                            const SizedBox(height: 10),
                            Text(show.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                            Text(show.meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall
                                    ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: Space.section),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.page),
                child: _EditorsPick(shows: d.picks),
              ),
              const SizedBox(height: Space.section),
              SectionHeader(title: s.charts, action: s.fullCharts, onAction: () => context.push('/charts')),
              for (var i = 0; i < d.charts.length; i++) ChartRow(rank: i + 1, show: d.charts[i]),
              if (d.charts.isEmpty) ChartsPlaceholder(status: d.chartsStatus),
              // 收尾：按话题浏览，点了切到对应分类（底部不空着，也给继续逛的入口）。
              const SizedBox(height: Space.section),
              SectionHeader(title: s.browseCategories),
              TopicGrid(onTap: _openTopic),
            ] else ...[
              const SizedBox(height: Space.section),
              SectionHeader(title: s.topInCategory(s.categories[_chip])),
              CategoryShows(topic: _chip - 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.state,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.textPrimary : c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? c.textPrimary : c.divider),
        ),
        child: Text(label,
            style: context.text.labelLarge?.copyWith(
              color: selected ? c.bg : c.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            )),
      ),
    );
  }
}

class _ContinueCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ep = np.episode!;
    return Container(
      padding: const EdgeInsets.all(16),
      // 深色模式用细描边代替阴影（阴影在深色背景上看不出）。
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        boxShadow: dark ? null : Shadows.card,
        border: dark ? Border.all(color: const Color(0xFF232327)) : null,
      ),
      child: Row(
        children: [
          // 封面和标题点了进单集详情；右边的圆键直接播放。
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openEpisode(context, ep.id),
              child: Row(
                children: [
                  Cover(show: showById(ep.showId), size: 76, radius: 16, showTitle: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.continueListening,
                            style: context.text.bodySmall?.copyWith(color: c.accentText, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(ep.fullTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700, height: 22 / 16)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: np.progress,
                                  minHeight: 4,
                                  color: c.accent,
                                  backgroundColor: c.segmentTrack,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 剩不到一分钟按「已播完」显示，避免出现「剩余 0 分钟」。
                            Text(np.remaining.inMinutes < 1 ? s.played : s.remaining(np.remaining.inMinutes),
                                style: context.text.bodySmall
                                    ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: s.play,
            child: GestureDetector(
              onTap: () {
                if (!np.playing) ref.read(playerProvider.notifier).toggle();
                context.push('/player');
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.textPrimary, shape: BoxShape.circle),
                child: Icon(Icons.play_arrow_rounded, color: c.bg, size: 26),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorsPick extends ConsumerWidget {
  const _EditorsPick({required this.shows});
  final List<Show> shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = dark ? const Color(0xFF1F1B18) : const Color(0xFFEFEAE2);
    // 整张卡片点了进合集页；「收听合集」按钮直接开始播放。
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/collection'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(Radii.card),
          border: dark ? Border.all(color: const Color(0xFF2B2521)) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.editorsPick,
                style: context.text.bodySmall?.copyWith(color: c.accentText, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            // 合集标题与简介按语言写在 ARB 里；接编辑后台后换成后台配置。
            Text(s.pickTitle, style: context.text.titleLarge),
            const SizedBox(height: 6),
            Text(s.pickBody,
                style: context.text.labelLarge?.copyWith(color: c.textSecondary, fontWeight: FontWeight.w400)),
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < shows.length; i++)
                  Transform.translate(
                    offset: Offset(-10.0 * i, 0),
                    // 叠放的小封面用卡片底色描边隔开。
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Radii.small),
                        border: Border.all(color: cardBg, width: 2),
                      ),
                      child: Cover(show: shows[i], size: 40, radius: 10),
                    ),
                  ),
                const SizedBox(width: Space.m),
                // 按钮只占叠放封面右边剩下的宽度，靠右；英文「Play collection」放不下时文字等比缩小，不出屏。
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PillButton(
                      label: s.playCollection,
                      icon: Icons.play_arrow_rounded,
                      kind: dark ? PillKind.accent : PillKind.dark,
                      height: 44,
                      radius: 14,
                      onTap: () => playCollection(context, ref, shows),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 榜单还没有内容时：加载中，或加载失败可重试（没网且从没取到过榜单时才会出现）。
class ChartsPlaceholder extends ConsumerWidget {
  const ChartsPlaceholder({super.key, required this.status, this.onRetry});
  final ChartsStatus status;

  /// 默认重试总榜。
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final style = context.text.bodyMedium?.copyWith(color: c.textTertiary);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 0),
      child: status == ChartsStatus.failed
          // 窄屏英文「Couldn't load the charts」+「Try again」一行放不下，用 Wrap 自动换行（0.1.10 曾被挤出屏幕）。
          ? Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s.chartsFailed, style: style),
                TextButton(
                  onPressed: onRetry ?? () => ref.read(discoverProvider.notifier).refresh(),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.accent),
                  child: Text(s.retry),
                ),
              ],
            )
          : SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary)),
                  const SizedBox(width: 10),
                  Flexible(child: Text(s.loadingCharts, style: style, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
    );
  }
}

/// 某个分类的热门节目（英文为美区分类榜，中文为示例节目）。
class CategoryShows extends ConsumerWidget {
  const CategoryShows({super.key, required this.topic});
  final int topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    return ref.watch(categoryShowsProvider(topic)).when(
          data: (shows) => shows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(Space.page, 12, Space.page, 0),
                  child: Text(s.noShowsInCategory,
                      textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                )
              : Column(
                  children: [
                    for (var i = 0; i < shows.length; i++) ChartRow(rank: i + 1, show: shows[i]),
                  ],
                ),
          loading: () => const ChartsPlaceholder(status: ChartsStatus.loading),
          error: (_, __) => ChartsPlaceholder(
            status: ChartsStatus.failed,
            onRetry: () => ref.invalidate(categoryShowsProvider(topic)),
          ),
        );
  }
}
