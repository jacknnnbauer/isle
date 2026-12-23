import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../state/feeds.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'feed_actions.dart';

/// 播一组单集：第一集马上播放并展开播放页，其余按顺序放进待播（排在已有待播前面）。
void playEpisodes(BuildContext context, WidgetRef ref, List<Episode> episodes) {
  final playable = [
    for (final e in episodes)
      if (e.audioUrl != null) e
  ];
  if (playable.isEmpty) return;
  ref.read(queueProvider.notifier).putFirst([for (final e in playable.skip(1)) e.id]);
  ref.read(playerProvider.notifier).play(playable.first);
  context.push('/player');
}

/// 收听合集：每个节目取最新一集，依次播放。还没读过 RSS 的节目先读（并行，盖一层进度提示），
/// 读不到的跳过；一个都没读到就提示。
Future<void> playCollection(BuildContext context, WidgetRef ref, List<Show> shows) async {
  final s = ref.read(stringsProvider);
  final missing = [
    for (final show in shows)
      if (show.feedUrl != null && !ref.read(feedsProvider).containsKey(show.id)) show,
  ];
  if (missing.isNotEmpty) {
    await withProgress(context, ValueNotifier(s.loadingCollection), () async {
      await Future.wait([
        for (final show in missing) _loadLatest(ref, show),
      ]);
    });
    if (!context.mounted) return;
  }
  final episodes = ref.read(episodesProvider);
  final latest = [
    for (final show in shows)
      if (episodes.ofShow(show.id).where((e) => e.audioUrl != null).firstOrNull case final e?) e,
  ];
  if (latest.isEmpty) {
    showToast(context, s.collectionFailed);
    return;
  }
  playEpisodes(context, ref, latest);
}

/// 只要最新一集，先向 Apple 目录要最近几集；要不到再读整个 RSS。
Future<void> _loadLatest(WidgetRef ref, Show show) async {
  final feeds = ref.read(feedsProvider.notifier);
  if (await feeds.showRecent(show)) return;
  try {
    await feeds.fetch(show.feedUrl!);
  } on Object {
    // 读不到的节目跳过，由调用方统一提示。
  }
}

/// 小圆形播放键（行尾用）：整行点了进详情，点它直接播放。
class PlayCircleButton extends StatelessWidget {
  const PlayCircleButton({super.key, required this.onTap, required this.label, this.tone});
  final VoidCallback onTap;
  final String label;

  /// 色块外观下的底色（节目的颜色）；不给就用番茄色。
  final BlockTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: Space.minTap,
          height: Space.minTap,
          decoration: c.block
              ? BoxDecoration(color: tone?.of(context) ?? c.accent, borderRadius: BorderRadius.circular(22))
              : BoxDecoration(color: c.surface, shape: BoxShape.circle, border: Border.all(color: c.divider)),
          child: Icon(Icons.play_arrow_rounded,
              size: c.block ? 24 : 20, color: c.block ? tone?.on ?? c.onAccent : c.textPrimary),
        ),
      ),
    );
  }
}
