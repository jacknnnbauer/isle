import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'download_button.dart';
import 'item_actions.dart';

/// 丰富模式单集行：日期 → 标题 → 简介 → 播放胶囊与操作。
class EpisodeRow extends ConsumerWidget {
  const EpisodeRow({super.key, required this.episode});
  final Episode episode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final e = episode;
    // 时长放在第一行的「日期 · 时长」里，胶囊只说状态：剩余 / 已播完 / 已下载 / 播放。
    final pillLabel = e.inProgress
        ? s.remaining(e.remaining.inMinutes)
        : e.done
            ? s.played
            : e.downloaded
                ? s.downloaded
                : s.play;
    final meta = [e.dateLabel, if (e.duration > Duration.zero) s.minutes(e.duration.inMinutes)]
        .where((x) => x.isNotEmpty)
        .join(' · ');
    final queued = ref.watch(queueProvider).contains(e.id);
    final pillBg = e.inProgress ? c.accentTint : c.segmentTrack;
    final pillFg = e.inProgress ? c.accentText : (e.done ? c.textTertiary : c.textPrimary);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第一行：日期 · 时长，新单集带一个小标签。
          Row(
            children: [
              Flexible(
                child: Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600),
                ),
              ),
              if (e.isNew) ...[
                const SizedBox(width: Space.s),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: c.accentTint, borderRadius: BorderRadius.circular(6)),
                  child: Text(s.newBadge,
                      style: context.text.labelSmall?.copyWith(color: c.accentText, fontWeight: FontWeight.w700)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          // 标题和简介点了进单集详情。
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => openEpisode(context, e.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.fullTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w700, height: 23 / 16)),
                if (e.summary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(e.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall
                          ?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400, height: 1.45)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  ref.read(playerProvider.notifier).play(e);
                  context.push('/player');
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.fromLTRB(5, 0, 14, 0),
                  decoration: BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: e.inProgress ? c.accent : c.surface,
                          shape: BoxShape.circle,
                        ),
                        child:
                            Icon(Icons.play_arrow_rounded, size: 18, color: e.inProgress ? c.onAccent : c.textPrimary),
                      ),
                      const SizedBox(width: 8),
                      Text(pillLabel,
                          style: context.text.bodySmall?.copyWith(color: pillFg, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              DownloadButton(episode: e),
              if (e.audioUrl != null)
                TapIcon(
                    icon: queued ? Icons.playlist_add_check_rounded : Icons.playlist_add_rounded,
                    label: queued ? s.removeFromQueue : s.addToQueue,
                    size: 22,
                    color: queued ? c.accent : c.textSecondary,
                    onTap: () => toggleQueue(context, ref, e)),
              TapIcon(
                  icon: Icons.more_horiz_rounded,
                  label: s.more,
                  size: 22,
                  color: c.textSecondary,
                  // 单集行只出现在节目页，「查看节目」就是当前页，不放。
                  onTap: () => showEpisodeActions(context, ref, e, includeGoToShow: false)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 简洁模式单集行：纯文字 + 描边播放圆键。
class SimpleEpisodeRow extends ConsumerWidget {
  const SimpleEpisodeRow({super.key, required this.episode, this.showName, this.onOpen});
  final Episode episode;
  final String? showName;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final e = episode;
    final meta = e.inProgress
        ? s.remaining(e.remaining.inMinutes)
        : e.done
            ? s.played
            : s.minutes(e.duration.inMinutes);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.l),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(140)))),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpen ?? () => openEpisode(context, e.id),
              // 简洁模式不放「更多」按钮，长按出同一个菜单。带节目名的（首页）才需要「查看节目」。
              onLongPress: () => showEpisodeActions(context, ref, e, includeGoToShow: showName != null),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(showName == null ? e.dateLabel : '$showName · ${e.dateLabel}',
                      style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                  const SizedBox(height: 4),
                  Text(e.fullTitle,
                      style: context.text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 22 / 16,
                        color: e.done ? c.textTertiary : c.textPrimary,
                      )),
                  const SizedBox(height: 4),
                  Text(meta,
                      style: context.text.bodySmall?.copyWith(
                        color: e.inProgress ? c.accentText : c.textTertiary,
                        fontWeight: FontWeight.w400,
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Semantics(
            button: true,
            label: s.play,
            child: GestureDetector(
              onTap: () {
                ref.read(playerProvider.notifier).play(e);
                context.push('/player');
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.divider)),
                child: Icon(Icons.play_arrow_rounded, size: 20, color: c.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
