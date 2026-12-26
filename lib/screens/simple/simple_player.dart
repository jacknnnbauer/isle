import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/cover_gestures.dart';
import '../../widgets/item_actions.dart';
import '../../widgets/desktop_popup.dart';

/// 简洁模式播放页：跟随主题，小封面、居中大标题、细进度条、三个控制键。
class SimplePlayerPage extends ConsumerWidget {
  const SimplePlayerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final c = context.colors;
    final media = MediaQuery.of(context);
    final ep = np.episode;
    if (ep == null) return Scaffold(backgroundColor: c.bgSimple);
    final show = showById(ep.showId);

    return Scaffold(
      backgroundColor: c.bgSimple,
      body: GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 300) context.pop();
        },
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, media.padding.top, 12, media.padding.bottom + 16),
          child: Column(
            children: [
              Row(
                children: [
                  TapIcon(
                      icon: Icons.keyboard_arrow_down_rounded, size: 28, label: s.collapse, onTap: () => context.pop()),
                  const Spacer(),
                  TapIcon(
                      icon: Icons.more_horiz_rounded,
                      label: s.more,
                      // 简洁播放页没有睡眠定时按钮，放在菜单里。
                      onTap: () => showEpisodeActions(context, ref, ep, includeSleepTimer: true)),
                ],
              ),
              const Spacer(flex: 2),
              // 双击封面播放 / 暂停（不支持左右滑切集）。
              CoverGestures(
                playing: np.playing,
                onToggle: player.toggle,
                child: Cover(show: show, size: 132, radius: 22),
              ),
              const SizedBox(height: 36),
              // 节目名点了进节目页，标题点了看单集详情（都叠在播放页上）。
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openShow(context, show.id),
                child: Text('${show.title}${ep.number.isEmpty ? '' : ' · ${ep.number}'}',
                    style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openEpisode(context, ep.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(ep.title,
                      textAlign: TextAlign.center, style: context.text.headlineMedium?.copyWith(height: 38 / 28)),
                ),
              ),
              const Spacer(flex: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        activeTrackColor: c.textPrimary,
                        inactiveTrackColor: c.divider,
                        thumbColor: c.textPrimary,
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                      ),
                      child: Slider(value: np.progress, onChanged: player.seekFraction),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(formatClock(np.position), style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                        const Spacer(),
                        Text(formatClock(-np.remaining),
                            style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Semantics(
                    button: true,
                    label: s.back15,
                    child: GestureDetector(
                      onTap: () => player.skip(-15),
                      child: SizedBox(
                          width: 52,
                          height: 52,
                          child: Center(child: SkipIcon(seconds: -15, color: c.textPrimary, size: 30))),
                    ),
                  ),
                  const SizedBox(width: 36),
                  Semantics(
                    button: true,
                    label: np.playing ? s.pause : s.play,
                    child: GestureDetector(
                      onTap: player.toggle,
                      onLongPressStart: (_) => player.startBoost(),
                      onLongPressEnd: (_) => player.endBoost(),
                      // 载入 / 缓冲时外圈转一圈。
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(color: c.textPrimary, shape: BoxShape.circle),
                            child: Icon(np.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                size: 32, color: c.bg),
                          ),
                          if (np.playing && np.buffering)
                            SizedBox(
                              width: 78,
                              height: 78,
                              child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 36),
                  Semantics(
                    button: true,
                    label: s.fwd30,
                    child: GestureDetector(
                      onTap: () => player.skip(30),
                      child: SizedBox(
                          width: 52,
                          height: 52,
                          child: Center(child: SkipIcon(seconds: 30, color: c.textPrimary, size: 30))),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: player.cycleSpeed,
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.textSecondary),
                    child: Text('${np.effectiveSpeed}×', style: context.text.labelLarge),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _showSimpleChapters(context),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.textSecondary),
                    child: Text(s.chapters, style: context.text.labelLarge),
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

void _showSimpleChapters(BuildContext context) {
  showModalBottomSheet<void>(
    context: popupContext(context),
    backgroundColor: context.colors.bgSimple,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.card))),
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final s = ref.watch(stringsProvider);
        final np = ref.watch(playerProvider);
        final c = context.colors;
        final chapters = np.episode?.chapters ?? const [];
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.pageSimple, 16, Space.pageSimple, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.chapters, style: context.text.titleSmall),
                const SizedBox(height: 8),
                if (chapters.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.l),
                    child: Text(s.noChapters, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                  ),
                for (var i = 0; i < chapters.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      ref.read(playerProvider.notifier).jumpToChapter(i);
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(140)))),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Text(formatClock(chapters[i].start),
                                style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                          ),
                          Expanded(
                            child: Text(chapters[i].title,
                                style: context.text.bodyMedium?.copyWith(
                                  fontWeight: np.chapterIndex == i ? FontWeight.w700 : FontWeight.w400,
                                  color: np.chapterIndex == i ? c.accentText : c.textPrimary,
                                )),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
