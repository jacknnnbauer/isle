import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../state/downloads.dart';
import '../state/feeds.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../state/sleep_timer.dart';
import 'action_sheet.dart';
import 'common.dart';
import 'download_button.dart';
import 'feed_actions.dart';

/// 加入 / 移出待播，并提示一句。
void toggleQueue(BuildContext context, WidgetRef ref, Episode e) {
  final queue = ref.read(queueProvider.notifier);
  if (queue.contains(e.id)) {
    queue.remove(e.id);
  } else {
    queue.add(e.id);
    showToast(context, ref.read(stringsProvider).addedToQueue);
  }
}

/// 单集的「更多」：标记已听 / 未听、待播、下载、分享、查看节目。
/// 正在播放的这集不出现「标记」和「待播」（进度由播放器管，它也不需要排队）。
Future<void> showEpisodeActions(
  BuildContext context,
  WidgetRef ref,
  Episode e, {
  bool immersive = false,
  bool includeGoToShow = true,
  bool includeSleepTimer = false,
}) {
  final s = ref.read(stringsProvider);
  final current = ref.read(playerProvider).episode?.id == e.id;
  final queued = ref.read(queueProvider).contains(e.id);
  final downloading = !e.downloaded && ref.read(downloadsProvider).containsKey(e.id);
  final show = showById(e.showId);
  return showActionSheet(
    context,
    title: e.fullTitle,
    immersive: immersive,
    actions: [
      if (includeSleepTimer)
        SheetAction(
          icon: Icons.bedtime_outlined,
          label: s.sleepTimer,
          onTap: () => showSleepTimerSheet(context, ref, immersive: immersive),
        ),
      if (!current && !e.done && e.duration > Duration.zero)
        SheetAction(
          icon: Icons.check_circle_outline_rounded,
          label: s.markPlayed,
          onTap: () => ref.read(progressProvider.notifier).save(e.id, e.duration),
        ),
      if (!current && e.listened > Duration.zero)
        SheetAction(
          icon: Icons.radio_button_unchecked_rounded,
          label: s.markUnplayed,
          onTap: () => ref.read(progressProvider.notifier).save(e.id, Duration.zero),
        ),
      if (!current && e.audioUrl != null)
        SheetAction(
          icon: queued ? Icons.playlist_remove_rounded : Icons.playlist_add_rounded,
          label: queued ? s.removeFromQueue : s.addToQueue,
          onTap: () => toggleQueue(context, ref, e),
        ),
      if (e.downloaded)
        SheetAction(
          icon: Icons.delete_outline_rounded,
          label: s.removeDownload,
          onTap: () => confirmDeleteDownload(context, ref, e),
        )
      else if (e.audioUrl != null && !downloading)
        SheetAction(
          icon: Icons.download_rounded,
          label: s.download,
          onTap: () => ref.read(downloadsProvider.notifier).download(e),
        ),
      if (e.audioUrl != null)
        SheetAction(
          icon: Icons.ios_share_rounded,
          label: s.share,
          onTap: () => SharePlus.instance.share(ShareParams(text: '${show.title} · ${e.title}\n${e.audioUrl}')),
        ),
      if (includeGoToShow)
        SheetAction(
          icon: Icons.podcasts_rounded,
          label: s.goToShow,
          onTap: () => openShow(context, e.showId),
        ),
    ],
  );
}

/// 节目的「分享」：有 RSS 的带上链接，别的播客 App 能直接订阅。
Future<void> shareShow(Show show) => SharePlus.instance.share(
      ShareParams(text: show.feedUrl == null ? show.title : '${show.title}\n${show.feedUrl}'),
    );

/// 节目的「更多」：复制 RSS、刷新、全部标为已听、取消订阅。
Future<void> showShowActions(BuildContext context, WidgetRef ref, Show show) {
  final s = ref.read(stringsProvider);
  final subscribed = ref.read(subscriptionsProvider).contains(show.id);
  final feedUrl = show.feedUrl;
  return showActionSheet(
    context,
    title: show.title,
    actions: [
      if (feedUrl != null) ...[
        SheetAction(
          icon: Icons.link_rounded,
          label: s.copyRss,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: feedUrl));
            if (context.mounted) showToast(context, s.rssCopied);
          },
        ),
        SheetAction(
          icon: Icons.refresh_rounded,
          label: s.refreshShow,
          onTap: () async {
            try {
              await ref.read(feedsProvider.notifier).fetch(feedUrl);
            } on Object catch (e) {
              if (context.mounted) showToast(context, feedErrorText(s, e));
            }
          },
        ),
      ],
      SheetAction(
        icon: Icons.done_all_rounded,
        label: s.markAllPlayed,
        onTap: () {
          final progress = ref.read(progressProvider.notifier);
          final current = ref.read(playerProvider).episode?.id;
          for (final e in ref.read(episodesProvider).ofShow(show.id)) {
            if (e.id != current && !e.done && e.duration > Duration.zero) progress.save(e.id, e.duration);
          }
        },
      ),
      if (subscribed)
        SheetAction(
          icon: Icons.remove_circle_outline_rounded,
          label: s.unsubscribe,
          destructive: true,
          onTap: () => ref.read(subscriptionsProvider.notifier).toggle(show.id),
        ),
    ],
  );
}

/// 睡眠定时：关 / 15～60 分钟 / 本集结束，当前选项打勾。
Future<void> showSleepTimerSheet(BuildContext context, WidgetRef ref, {bool immersive = false}) {
  final s = ref.read(stringsProvider);
  final timer = ref.read(sleepTimerProvider);
  final ctrl = ref.read(sleepTimerProvider.notifier);
  return showActionSheet(
    context,
    title: s.sleepTimer,
    immersive: immersive,
    actions: [
      SheetAction(icon: Icons.timer_off_outlined, label: s.sleepOff, selected: !timer.active, onTap: ctrl.off),
      for (final m in SleepTimerNotifier.options)
        SheetAction(
          icon: Icons.timer_outlined,
          label: s.sleepMinutes(m),
          selected: timer.minutes == m,
          onTap: () => ctrl.start(m),
        ),
      SheetAction(
        icon: Icons.hourglass_bottom_rounded,
        label: s.sleepEndOfEpisode,
        selected: timer.endOfEpisode,
        onTap: ctrl.endOfEpisode,
      ),
    ],
  );
}
