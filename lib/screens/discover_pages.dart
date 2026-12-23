import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state/discover.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import '../widgets/chart_row.dart';
import '../widgets/common.dart';
import '../widgets/cover.dart';
import '../widgets/feed_actions.dart';
import '../widgets/play_actions.dart';
import '../widgets/scroll_hide_dock.dart';
import 'block/block_home.dart' show ShowMosaic;

/// 首页二级页的通用外壳：返回 + 大标题，下面是可滚动内容（随滚动收起底栏）。
class SubPage extends ConsumerWidget {
  const SubPage({super.key, required this.title, required this.children, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// 右上角按钮（如「更多」）。
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: c.bg,
      body: ScrollHideDock(
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, top, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                TapIcon(icon: Icons.arrow_back_ios_new_rounded, size: 20, label: s.back, onTap: () => context.pop()),
                const Spacer(),
                ...actions,
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, Space.xs, Space.page, Space.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (subtitle != null)
                    Text(subtitle!,
                        style: context.text.bodySmall?.copyWith(color: c.accentText, fontWeight: FontWeight.w700)),
                  Text(title, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// 「为你推荐 · 查看全部」：两列封面网格。
class ForYouPage extends ConsumerWidget {
  const ForYouPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final shows = ref.watch(discoverProvider).recommended;
    if (c.block) {
      return SubPage(
        title: s.forYou,
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: ShowMosaic(shows: shows)),
        ],
      );
    }
    return SubPage(
      title: s.forYou,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 14) / 2;
            return Wrap(
              spacing: 14,
              runSpacing: 20,
              children: [
                for (final show in shows)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openAnyShow(context, ref, show),
                    child: SizedBox(
                      width: w,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Cover(show: show, size: w, showTitle: true, radius: Radii.cover),
                          const SizedBox(height: 10),
                          Text(show.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                          Text(show.meta.isNotEmpty ? show.meta : show.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }
}

/// 「完整榜单」：英文为美区 Top 50，中文为全部示例节目。
class ChartsPage extends ConsumerWidget {
  const ChartsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final charts = ref.watch(fullChartsProvider);
    final style = context.text.bodyMedium?.copyWith(color: c.textTertiary);
    return SubPage(
      title: s.charts,
      children: charts.when(
        data: (shows) => [for (var i = 0; i < shows.length; i++) ChartRow(rank: i + 1, show: shows[i])],
        loading: () => [
          Padding(
            padding: const EdgeInsets.only(top: Space.l),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary)),
              const SizedBox(width: 10),
              Text(s.loadingCharts, style: style),
            ]),
          ),
        ],
        error: (_, __) => [
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(s.chartsFailed, style: style),
            TextButton(
              onPressed: () => ref.invalidate(fullChartsProvider),
              style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.accent),
              child: Text(s.retry),
            ),
          ]),
        ],
      ),
    );
  }
}

/// 编辑精选合集页：标题、简介、「收听合集」，下面是合集里的节目（可进入、可订阅）。
class CollectionPage extends ConsumerWidget {
  const CollectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final shows = ref.watch(discoverProvider).picks;
    return SubPage(
      subtitle: s.editorsPick,
      title: s.pickTitle,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.pickBody, style: context.text.bodyLarge?.copyWith(color: c.textSecondary, height: 1.5)),
              const SizedBox(height: Space.l),
              PillButton(
                label: s.playCollection,
                icon: Icons.play_arrow_rounded,
                kind: PillKind.accent,
                height: 52,
                expand: true,
                onTap: () => playCollection(context, ref, shows),
              ),
              const SizedBox(height: Space.l),
            ],
          ),
        ),
        for (final show in shows) ChartRow(show: show),
      ],
    );
  }
}
