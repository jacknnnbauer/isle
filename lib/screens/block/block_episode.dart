import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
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
import '../../widgets/download_button.dart';
import '../../widgets/item_actions.dart';

/// 「色块」外观的单集页：标题是主角，下面一条通栏播放键；有章节的可以点着听，最后是完整简介。
class BlockEpisodePage extends ConsumerWidget {
  const BlockEpisodePage({super.key, required this.episodeId});
  final String episodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final e = ref.watch(episodesProvider).where((x) => x.id == episodeId).firstOrNull;
    // 取消订阅后单集可能已不在列表里：只留返回。
    if (e == null) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: TapIcon(icon: Icons.arrow_back_ios_new_rounded, size: 20, label: s.back, onTap: () => context.pop()),
          ),
        ),
      );
    }
    final show = showById(e.showId);
    final tone = toneOf(ref, show);
    final np = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final current = np.episode?.id == e.id;
    final playing = current && np.playing;
    final queued = ref.watch(queueProvider).contains(e.id);
    final left = current ? np.remaining : e.remaining;
    final started = current ? np.position > Duration.zero && left > Duration.zero : e.inProgress;
    final total = current ? np.duration : e.duration;
    final meta = [
      e.dateLabel,
      if (e.duration > Duration.zero) s.minutes(e.duration.inMinutes),
      if (e.sizeMb case final mb?) '$mb MB',
    ].where((x) => x.isNotEmpty).join(' · ');

    void playFrom(int chapter) {
      if (!current) return player.play(e, from: e.chapters[chapter].start);
      player.jumpToChapter(chapter);
      if (!np.playing) player.toggle();
    }

    return BlockHeroPage(
      tone: tone,
      actions: (color, background) => [
        TapIcon(
            icon: Icons.arrow_back_ios_new_rounded,
            size: 20,
            label: s.back,
            color: color,
            background: background,
            onTap: () => context.pop()),
        const Spacer(),
        if (!current && e.audioUrl != null)
          TapIcon(
            icon: queued ? Icons.playlist_add_check_rounded : Icons.playlist_add_rounded,
            size: 26,
            label: queued ? s.removeFromQueue : s.addToQueue,
            color: color,
            background: background,
            onTap: () => toggleQueue(context, ref, e),
          ),
        if (e.audioUrl != null)
          DecoratedBox(
            decoration: BoxDecoration(color: background, shape: BoxShape.circle),
            child: DownloadButton(episode: e, size: 24, tint: color),
          ),
        TapIcon(
          icon: Icons.more_horiz_rounded,
          label: s.more,
          color: color,
          background: background,
          onTap: () => showEpisodeActions(context, ref, e),
        ),
      ],
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e.fullTitle, style: blockText(heroTitleSize(e.fullTitle).clamp(24, 36), color: tone.on, height: 1.18)),
          const SizedBox(height: 16),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => openShow(context, show.id),
            child: Row(
              children: [
                Cover(show: show, size: 48, radius: 16),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(show.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                      if (meta.isNotEmpty)
                        Text(meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: tone.on),
              ],
            ),
          ),
          if (started && total > Duration.zero) ...[
            const SizedBox(height: 16),
            WavyLine(
              value: 1 - left.inMilliseconds / total.inMilliseconds,
              playing: playing,
              color: tone.button(context),
              track: tone.on.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 4),
            Text(s.remaining(left.inMinutes),
                style: context.text.bodySmall?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
          ] else if (e.done) ...[
            const SizedBox(height: 12),
            Text(s.played, style: context.text.bodySmall?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
          ],
          if (e.audioUrl != null) ...[
            const SizedBox(height: 16),
            MorphPlayButton(
              width: double.infinity,
              height: 72,
              iconSize: 40,
              playing: playing,
              buffering: np.buffering,
              label: playing ? s.pause : s.play,
              color: tone.button(context),
              iconColor: tone.onButton,
              onTap: () => current ? player.toggle() : player.play(e),
            ),
          ],
        ],
      ),
      children: [
        if (e.chapters.isNotEmpty) ...[
          const SizedBox(height: 26),
          SectionHeader(title: s.chapters),
          const SizedBox(height: 6),
          for (final (i, ch) in e.chapters.indexed)
            _ChapterRow(chapter: ch, tone: tone, active: current && np.chapterIndex == i, onTap: () => playFrom(i)),
        ],
        const SizedBox(height: 26),
        SectionHeader(title: s.showNotes),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 0),
          child: SelectableText(
            e.summary.isEmpty ? s.noShowNotes : e.summary,
            style: context.text.bodyLarge
                ?.copyWith(color: e.summary.isEmpty ? c.textTertiary : c.textSecondary, height: 1.7),
          ),
        ),
      ],
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({required this.chapter, required this.tone, required this.active, required this.onTap});
  final Chapter chapter;
  final BlockTone tone;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? tone.on : context.colors.textPrimary;
    final style = context.text.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w700);
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: withTick(onTap),
        child: AnimatedContainer(
          duration: Motion.state,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: active ? tone.of(context) : tone.of(context).withAlpha(0),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 58),
                child: Text(formatClock(chapter.start),
                    style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(chapter.title, style: style)),
            ],
          ),
        ),
      ),
    );
  }
}
