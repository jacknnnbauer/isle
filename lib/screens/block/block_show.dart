import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
import '../../platform.dart';
import '../../state/feeds.dart';
import '../../state/library.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../state/tones.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/block_hero.dart';
import '../../widgets/block_shapes.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/feed_load_status.dart';
import '../../widgets/item_actions.dart';
import '../../widgets/tabs.dart';
import 'block_home.dart' show ShowMosaic;

/// 「色块」外观的节目页：顶部整块是节目色，按钮和播放键的颜色都跟着节目走。
class BlockShowPage extends ConsumerStatefulWidget {
  const BlockShowPage({super.key, required this.showId});
  final String showId;

  @override
  ConsumerState<BlockShowPage> createState() => _BlockShowPageState();
}

class _BlockShowPageState extends ConsumerState<BlockShowPage> {
  bool _bell = false;
  int _tab = 0;
  int _direction = 1;
  DateTime _switchedAt = DateTime(0);
  bool _oldestFirst = false;
  bool _unplayedOnly = false;

  /// 只在刚切换 Tab 时做进场动画，滚动时新出现的行不动。
  Widget _enter(String key, Widget child) => TabEnter(
        key: ValueKey('$key-$_tab'),
        direction: _direction,
        animate: DateTime.now().difference(_switchedAt) < const Duration(milliseconds: 400),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final show = showById(widget.showId);
    final tone = toneOf(ref, show);
    final eps = ref.watch(episodesProvider).ofShow(show.id);
    final others = [
      for (final x in ref.watch(showsProvider))
        if (x.id != show.id) x
    ];
    final subscribed = ref.watch(subscriptionsProvider).contains(show.id);
    // 没有别的节目可放时不显示「相似节目」，免得点进去是空的。
    final tabs = [s.episodes, s.about, if (others.isNotEmpty) s.similarShows];
    final tab = _tab.clamp(0, tabs.length - 1);
    var listed = _unplayedOnly ? eps.where((e) => !e.done).toList() : eps;
    if (_oldestFirst) listed = listed.reversed.toList();
    final count = show.episodeCount > 0 ? s.episodeCount(show.episodeCount) : '';

    final title = Text(show.title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: blockText(heroTitleSize(show.title), color: tone.on, height: 1.12));

    return BlockHeroPage(
      tone: tone,
      decoration: Positioned(
        right: -44,
        top: (isDesktop ? 0 : MediaQuery.paddingOf(context).top) + 30,
        child: Flower(size: 206, petals: 6, depth: 0.1, color: tone.partner.of(context)),
      ),
      actions: (color, background) => [
        TapIcon(
            icon: Icons.arrow_back_ios_new_rounded,
            size: 20,
            label: s.back,
            color: color,
            background: background,
            onTap: () => context.pop()),
        const Spacer(),
        TapIcon(
            icon: _bell ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
            size: 23,
            label: s.notify,
            color: color,
            background: background,
            onTap: () => setState(() => _bell = !_bell)),
        const SizedBox(width: 4),
        TapIcon(
            icon: Icons.ios_share_rounded,
            size: 21,
            label: s.share,
            color: color,
            background: background,
            onTap: () => shareShow(show)),
        const SizedBox(width: 4),
        TapIcon(
            icon: Icons.more_horiz_rounded,
            label: s.more,
            color: color,
            background: background,
            onTap: () => showShowActions(context, ref, show)),
      ],
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 宽窗口里封面和标题并排，省下一截高度。
          if (isWide(context))
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: title),
                Padding(
                  padding: const EdgeInsets.only(left: 20, right: 22),
                  child: Transform.rotate(angle: 0.09, child: Cover(show: show, size: 150, radius: 44)),
                ),
              ],
            )
          else ...[
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 22, top: 4),
                child: Transform.rotate(angle: 0.09, child: Cover(show: show, size: 128, radius: 38)),
              ),
            ),
            const SizedBox(height: 12),
            title,
          ],
          const SizedBox(height: 8),
          Text([show.author, show.meta, count].where((x) => x.isNotEmpty).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelLarge?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: HeroButton(
                  label: s.latestEpisode,
                  icon: Icons.play_arrow_rounded,
                  color: tone.button(context),
                  textColor: tone.onButton,
                  left: true,
                  onTap: eps.isEmpty
                      ? null
                      : () {
                          ref.read(playerProvider.notifier).play(eps.first);
                          openPlayer(context);
                        },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: HeroButton(
                  label: subscribed ? s.subscribed : s.subscribe,
                  icon: subscribed ? Icons.check_rounded : Icons.add_rounded,
                  color: Colors.white,
                  textColor: kInk,
                  left: false,
                  onTap: () => toggleSubscribeAny(context, ref, show),
                ),
              ),
            ],
          ),
        ],
      ),
      children: [
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Segmented(
              labels: tabs,
              index: tab,
              onChanged: (i) => setState(() {
                _direction = i > _tab ? 1 : -1;
                _tab = i;
                _switchedAt = DateTime.now();
              }),
            ),
          ),
        ),
        if (tab == 0) ...[
          _enter(
            'filters',
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 6, Space.page, 0),
              child: Row(
                children: [
                  _UnplayedToggle(
                    label: s.filterUnplayed,
                    tone: tone,
                    value: _unplayedOnly,
                    onTap: () => setState(() => _unplayedOnly = !_unplayedOnly),
                  ),
                  const Spacer(),
                  _SortToggle(
                    label: _oldestFirst ? s.sortOldest : s.sortNewest,
                    onTap: () => setState(() => _oldestFirst = !_oldestFirst),
                  ),
                ],
              ),
            ),
          ),
          FeedLoadStatus(showId: show.id, hasEpisodes: eps.isNotEmpty),
          for (final e in listed) _enter('ep-${e.id}', BlockEpisodeRow(episode: e, tone: tone)),
          FeedLoadStatus(showId: show.id, hasEpisodes: eps.isNotEmpty, footer: true),
        ] else if (tab == 1)
          _enter(
            'about',
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, 20, Space.page, 0),
              child: SelectableText(
                show.description,
                style: context.text.bodyLarge?.copyWith(color: c.textSecondary, height: 1.7),
              ),
            ),
          )
        else
          _enter(
            'similar',
            Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 0), child: ShowMosaic(shows: others)),
          ),
      ],
    );
  }
}

/// 「未播」：圆圈勾上时弹成节目色的小方块，和开关、播放键是同一套动作。
class _UnplayedToggle extends StatelessWidget {
  const _UnplayedToggle({required this.label, required this.tone, required this.value, required this.onTap});
  final String label;
  final BlockTone tone;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      toggled: value,
      child: Clickable(
        onTap: withTick(onTap),
        child: SizedBox(
          height: Space.minTap,
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: value ? tone.of(context) : c.segmentTrack,
                  borderRadius: BorderRadius.circular(value ? 8 : 12),
                ),
                child: value ? Icon(Icons.check_rounded, size: 18, color: tone.on) : null,
              ),
              const SizedBox(width: 8),
              Text(label, style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SortToggle extends StatelessWidget {
  const _SortToggle({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Clickable(
        onTap: withTick(onTap),
        child: SizedBox(
          height: Space.minTap,
          child: Row(
            children: [
              Icon(Icons.swap_vert_rounded, size: 20, color: context.colors.textPrimary),
              const SizedBox(width: 4),
              BumpText(label, style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 色块外观的单集行：没听完的前面有一个节目色的点；行点了进单集页，播放键直接播。
/// 下载、待播等在「更多」里，长按整行也能打开。
class BlockEpisodeRow extends ConsumerWidget {
  const BlockEpisodeRow({super.key, required this.episode, required this.tone});
  final Episode episode;
  final BlockTone tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final e = episode;
    final playing = ref.watch(playerProvider.select((p) => p.playing && p.episode?.id == e.id));
    final minutes = e.duration > Duration.zero ? s.minutes(e.duration.inMinutes) : '';
    final meta = [
      if (e.done) s.played,
      if (e.inProgress) s.remaining(e.remaining.inMinutes),
      e.dateLabel,
      if (!e.inProgress) minutes,
    ].where((x) => x.isNotEmpty).join(' · ');
    // 单集行只出现在节目页，「查看节目」就是当前页，不放。
    void more() => showEpisodeActions(context, ref, e, includeGoToShow: false);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, 0),
      child: Row(
        children: [
          Expanded(
            child: Clickable(
              hover: Hover.row,
              onTap: () => openEpisode(context, e.id),
              onLongPress: () {
                HapticFeedback.mediumImpact();
                more();
              },
              onSecondaryTap: more,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: e.done ? Colors.transparent : tone.of(context),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.fullTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.4,
                                color: e.done ? c.textTertiary : c.textPrimary,
                              )),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (e.downloaded) ...[
                                Icon(Icons.download_done_rounded,
                                    size: 15, color: c.textTertiary, semanticLabel: s.downloaded),
                                const SizedBox(width: 4),
                              ],
                              Flexible(
                                child: Text(meta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TapIcon(icon: Icons.more_horiz_rounded, size: 22, label: s.more, color: c.textTertiary, onTap: more),
          MorphPlayButton(
            width: 50,
            height: 44,
            iconSize: 25,
            playing: playing,
            label: playing ? s.pause : s.play,
            color: tone.of(context),
            iconColor: tone.on,
            onTap: () {
              if (playing) return ref.read(playerProvider.notifier).toggle();
              ref.read(playerProvider.notifier).play(e);
              openPlayer(context);
            },
          ),
        ],
      ),
    );
  }
}
