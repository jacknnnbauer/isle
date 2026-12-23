import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/sample_data.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/cover.dart';
import '../widgets/download_button.dart';
import '../widgets/item_actions.dart';
import '../widgets/scroll_hide_dock.dart';

/// 单集详情：封面、节目名（可点进节目）、标题、日期与时长、播放 / 下载 / 待播 / 更多，以及完整简介。
/// 两种界面模式共用，简洁模式只换底色、去掉阴影。
class EpisodePage extends ConsumerWidget {
  const EpisodePage({super.key, required this.episodeId});
  final String episodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final simple = ref.watch(settingsProvider.select((x) => x.isSimple));
    final top = MediaQuery.paddingOf(context).top;
    final bg = simple ? c.bgSimple : c.bg;
    final e = ref.watch(episodesProvider).where((x) => x.id == episodeId).firstOrNull;
    final back = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          TapIcon(icon: Icons.arrow_back_ios_new_rounded, size: 20, label: s.back, onTap: () => context.pop()),
          const Spacer(),
          if (e != null)
            TapIcon(
              icon: Icons.more_horiz_rounded,
              label: s.more,
              onTap: () => showEpisodeActions(context, ref, e),
            ),
        ],
      ),
    );
    // 取消订阅后单集可能已不在列表里：只留返回。
    if (e == null) {
      return Scaffold(backgroundColor: bg, body: Padding(padding: EdgeInsets.only(top: top), child: back));
    }

    final show = showById(e.showId);
    final np = ref.watch(playerProvider);
    final current = np.episode?.id == e.id;
    final playing = current && np.playing;
    final queued = ref.watch(queueProvider).contains(e.id);
    final meta = [
      e.dateLabel,
      if (e.duration > Duration.zero) s.minutes(e.duration.inMinutes),
      if (e.sizeMb case final mb?) '$mb MB',
    ].where((x) => x.isNotEmpty).join(' · ');
    final playLabel = playing
        ? s.pause
        : e.inProgress
            ? s.remaining(e.remaining.inMinutes)
            : e.done
                ? s.played
                : s.play;

    return Scaffold(
      backgroundColor: bg,
      body: ScrollHideDock(
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, top, 0, 120),
          children: [
            back,
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.page, Space.m, Space.page, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openShow(context, show.id),
                    child: Row(
                      children: [
                        Cover(show: show, size: 64, radius: 16, shadow: !simple),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(show.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodyLarge
                                      ?.copyWith(color: c.accentText, fontWeight: FontWeight.w700)),
                              if (show.author.isNotEmpty)
                                Text(show.author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: c.textTertiary),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(e.fullTitle, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(meta, style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                  ],
                  if (e.inProgress) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value:
                            e.duration.inMilliseconds == 0 ? 0 : e.listened.inMilliseconds / e.duration.inMilliseconds,
                        minHeight: 4,
                        color: c.accent,
                        backgroundColor: c.segmentTrack,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: PillButton(
                          label: playLabel,
                          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          kind: simple ? PillKind.dark : PillKind.accent,
                          expand: true,
                          height: 52,
                          onTap: e.audioUrl == null
                              ? null
                              : () {
                                  if (current) {
                                    ref.read(playerProvider.notifier).toggle();
                                  } else {
                                    ref.read(playerProvider.notifier).play(e);
                                  }
                                },
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      DownloadButton(episode: e),
                      if (!current && e.audioUrl != null)
                        TapIcon(
                          icon: queued ? Icons.playlist_add_check_rounded : Icons.playlist_add_rounded,
                          label: queued ? s.removeFromQueue : s.addToQueue,
                          color: queued ? c.accent : c.textSecondary,
                          onTap: () => toggleQueue(context, ref, e),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.section),
                  Text(s.showNotes, style: context.text.titleSmall),
                  const SizedBox(height: Space.s),
                  SelectableText(
                    e.summary.isEmpty ? s.noShowNotes : e.summary,
                    style: context.text.bodyMedium?.copyWith(
                      color: e.summary.isEmpty ? c.textTertiary : c.textSecondary,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
