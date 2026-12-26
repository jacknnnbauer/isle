import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../router.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../state/sleep_timer.dart';
import '../state/tones.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';
import 'common.dart';
import 'cover.dart';
import 'item_actions.dart';
import 'motion.dart';
import 'side_button.dart';

/// 电脑版三处播放控件（右栏、底栏、大播放页）共用的零件。

/// 右栏或底栏里的那张封面和整块面板的位置，大播放页从这里长开、缩回这里。
/// 两种布局各用各的，换布局时不会把一个变形成另一个。
final _columnKeys = (panel: GlobalKey(), cover: GlobalKey());
final _barKeys = (panel: GlobalKey(), cover: GlobalKey());

({Rect? panel, Rect? cover}) playerPanelRects() {
  Rect? of(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  return (
    panel: of(_columnKeys.panel) ?? of(_barKeys.panel),
    cover: of(_columnKeys.cover) ?? of(_barKeys.cover),
  );
}

/// 时间文字：等宽数字，走动时不抖。
TextStyle _clock(BuildContext context, Color color) => (context.text.bodySmall ?? const TextStyle()).copyWith(
      color: color,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

Color _sideColor(BuildContext context, BlockTone tone) => Color.alphaBlend(const Color(0x2E0A0418), tone.of(context));

/// 封面放在会转的花边里；点一下展开 / 收起大播放页。
class FlowerCover extends StatelessWidget {
  const FlowerCover({super.key, required this.show, required this.tone, required this.size, required this.playing});
  final Show show;
  final BlockTone tone;
  final double size;
  final bool playing;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Spinning(active: playing, child: Flower(size: size, color: tone.partner.of(context))),
            Cover(show: show, size: size * 0.75, circle: true),
          ],
        ),
      );
}

/// 波浪进度线，点或拖都能跳。
class SeekWave extends ConsumerWidget {
  const SeekWave({super.key, required this.tone});
  final BlockTone tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final np = ref.watch(playerProvider);
    return WavySeekBar(
      value: np.progress,
      playing: np.playing,
      onChanged: ref.read(playerProvider.notifier).seekFraction,
      semanticLabel: formatClock(np.position),
      color: tone.button(context),
      track: tone.on.withValues(alpha: 0.28),
      marks: [
        if (np.duration > Duration.zero)
          for (final ch in np.episode?.chapters ?? const <Chapter>[])
            ch.start.inMilliseconds / np.duration.inMilliseconds,
      ],
    );
  }
}

/// 波浪进度线，下面是已播和剩余时间。
class SeekBlock extends ConsumerWidget {
  const SeekBlock({super.key, required this.tone});
  final BlockTone tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final np = ref.watch(playerProvider);
    final style = _clock(context, tone.on);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SeekWave(tone: tone),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatClock(np.position), style: style),
            Text(formatClock(-np.remaining), style: style),
          ],
        ),
      ],
    );
  }
}

/// -15、播放、+30 拼成的一条。
class TransportRow extends ConsumerWidget {
  const TransportRow({super.key, required this.tone, this.height = 60});
  final BlockTone tone;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (playing, buffering) = ref.watch(playerProvider.select((p) => (p.playing, p.buffering)));
    final player = ref.read(playerProvider.notifier);
    Widget side(String label, String semantics, bool left, int seconds) => Expanded(
          flex: 10,
          child: SideButton(
            label: label,
            semantics: semantics,
            color: _sideColor(context, tone),
            textColor: tone.on,
            left: left,
            fontSize: height < 70 ? 16 : 20,
            onTap: () => player.skip(seconds),
          ),
        );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          side('-15', s.back15, true, -15),
          const SizedBox(width: 6),
          Expanded(
            flex: 14,
            child: MorphPlayButton(
              height: height,
              iconSize: height * 0.55,
              playing: playing,
              buffering: buffering,
              label: playing ? s.pause : s.play,
              color: tone.button(context),
              iconColor: tone.onButton,
              onTap: player.toggle,
            ),
          ),
          const SizedBox(width: 6),
          side('+30', s.fwd30, false, 30),
        ],
      ),
    );
  }
}

/// 倍速、睡眠定时、更多。
class PlayerTools extends ConsumerWidget {
  const PlayerTools({super.key, required this.tone, required this.episode});
  final BlockTone tone;
  final Episode episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final speed = ref.watch(playerProvider.select((p) => p.effectiveSpeed));
    final sleeping = ref.watch(sleepTimerProvider.select((t) => t.active));
    // 这一排常放在页面导航外面，弹出面板要用页面导航的 context。
    BuildContext page() => rootNavigatorKey.currentContext ?? context;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: s.speed,
          child: Clickable(
            onTap: ref.read(playerProvider.notifier).cycleSpeed,
            child: SizedBox(
              width: 58,
              height: Space.minTap,
              child: Center(child: BumpText(speedLabel(speed), style: blockText(16, color: tone.on))),
            ),
          ),
        ),
        TapIcon(
          icon: sleeping ? Icons.bedtime_rounded : Icons.bedtime_outlined,
          color: tone.on,
          label: s.sleepTimer,
          onTap: () => showSleepTimerSheet(page(), ref),
        ),
        TapIcon(
          icon: Icons.more_horiz_rounded,
          color: tone.on,
          label: s.more,
          onTap: () => showEpisodeActions(page(), ref, episode, includeGoToShow: false),
        ),
      ],
    );
  }
}

/// 待播列表：点一集就播它。
class QueueList extends ConsumerWidget {
  const QueueList({super.key, required this.tone, this.limit});
  final BlockTone tone;

  /// 最多放几集；不给就全放并能滚动。
  final int? limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(queueProvider);
    if (ids.isEmpty) return const SizedBox.shrink();
    final byId = {for (final e in ref.watch(episodesProvider)) e.id: e};
    final items = [
      for (final id in ids)
        if (byId[id] case final e?) e
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final shown = limit == null ? items : items.take(limit!).toList();
    final list = ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: limit != null,
      physics: limit != null ? const NeverScrollableScrollPhysics() : null,
      itemCount: shown.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(ref.watch(stringsProvider).upNext, style: blockText(17, color: tone.on)),
          );
        }
        final e = shown[i - 1];
        final show = showById(e.showId);
        return Clickable(
          hover: Hover.row,
          onTap: () => ref.read(playerProvider.notifier).play(e),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Cover(show: show, size: 40, radius: 13),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.fullTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                      Text(show.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(color: tone.onSoft)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return limit == null ? Expanded(child: list) : list;
  }
}

/// 三栏的右栏、一屏的左栏：一直显示正在播放，整块是节目的颜色。
class NowPlayingColumn extends ConsumerWidget {
  const NowPlayingColumn({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (ep, playing) = ref.watch(playerProvider.select((p) => (p.episode, p.playing)));
    final router = ref.read(routerProvider);
    if (ep == null) return const _Idle();
    final show = showById(ep.showId);
    final tone = toneOf(ref, show);
    return LayoutBuilder(builder: (context, box) {
      final art = math.min(box.maxWidth * 0.72, box.maxHeight * 0.32);
      return AnimatedContainer(
        key: _columnKeys.panel,
        duration: const Duration(milliseconds: 450),
        curve: Motion.curve,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Semantics(
                button: true,
                label: s.expandPlayer,
                child: Clickable(
                  hover: Hover.lift,
                  onTap: () => router.push('/player'),
                  child: Swap(
                    key: _columnKeys.cover,
                    id: show.id,
                    scale: true,
                    child: FlowerCover(show: show, tone: tone, size: art, playing: playing),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Clickable(
              onTap: () => router.go('/episode/${Uri.encodeComponent(ep.id)}'),
              child: Swap(
                id: ep.id,
                child: Text(ep.fullTitle,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: blockText(21, color: tone.on, height: 1.18)),
              ),
            ),
            const SizedBox(height: 4),
            Clickable(
              onTap: () => router.go('/show/${show.id}'),
              child: Text(show.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelLarge?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
            ),
            SeekBlock(tone: tone),
            const SizedBox(height: 10),
            TransportRow(tone: tone, height: 58),
            Center(child: PlayerTools(tone: tone, episode: ep)),
            QueueList(tone: tone),
          ],
        ),
      );
    });
  }
}

/// 还没播过任何东西时的右栏。
class _Idle extends ConsumerWidget {
  const _Idle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    const tone = BlockTone.lilac;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flower(
            size: 150,
            color: tone.partner.of(context),
            child: const Icon(Icons.play_arrow_rounded, size: 64, color: kInk),
          ),
          const SizedBox(height: 22),
          Text(s.nothingPlaying, textAlign: TextAlign.center, style: blockText(22, color: kInk)),
          const SizedBox(height: 6),
          Text(s.nothingPlayingHint,
              textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: kInk)),
        ],
      ),
    );
  }
}

/// 顶栏布局底部的播放条：中间是一条很长的波浪，点封面或标题展开。
class NowPlayingBar extends ConsumerWidget {
  const NowPlayingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final ep = ref.watch(playerProvider.select((p) => p.episode));
    // 第一次播放时，播放条从底下长出来。
    return AnimatedSize(
      duration: const Duration(milliseconds: 420),
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: ep == null ? const SizedBox(width: double.infinity) : _bar(context, ref, s, ep),
    );
  }

  Widget _bar(BuildContext context, WidgetRef ref, AppLocalizations s, Episode ep) {
    final show = showById(ep.showId);
    final tone = toneOf(ref, show);
    void expand() => ref.read(routerProvider).push('/player');
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxWidth > 1040;
      return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Motion.curve,
            key: _barKeys.panel,
            height: 92,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
            child: Row(
              children: [
                Clickable(
                  onTap: expand,
                  child: Row(
                    children: [
                      Swap(
                        key: _barKeys.cover,
                        id: show.id,
                        scale: true,
                        child: Cover(show: show, size: 62, radius: 20),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: roomy ? 220 : 150,
                        child: Swap(
                            id: ep.id,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ep.fullTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: blockText(16, color: tone.on, height: 1.2)),
                                const SizedBox(height: 2),
                                Text(show.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodySmall
                                        ?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                              ],
                            )),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: roomy ? 220 : 176, child: TransportRow(tone: tone, height: 54)),
                const SizedBox(width: 18),
                Expanded(child: SeekBlock(tone: tone)),
                const SizedBox(width: 8),
                if (roomy) PlayerTools(tone: tone, episode: ep),
                TapIcon(
                    icon: Icons.keyboard_arrow_up_rounded,
                    size: 30,
                    color: tone.on,
                    label: s.expandPlayer,
                    onTap: expand),
              ],
            ),
          ));
    });
  }
}
