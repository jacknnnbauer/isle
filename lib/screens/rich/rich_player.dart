import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/sample_data.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../state/sleep_timer.dart';
import '../../widgets/item_actions.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/cover_backdrop.dart';
import '../../widgets/cover_gestures.dart';
import '../../widgets/wave_seek_bar.dart';
import '../../widgets/desktop_popup.dart';

/// 丰富模式播放页：深色沉浸，只保留必要元素。下载、分享、睡眠定时收在「更多」与章节面板里。
/// 背景是封面放大模糊再压暗（每个节目自带颜色），播放键用封面主色（`cover_backdrop.dart`）。
class RichPlayerPage extends ConsumerWidget {
  const RichPlayerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final ep = np.episode;
    final media = MediaQuery.of(context);
    if (ep == null) return const Scaffold(backgroundColor: kPlayerBg);
    final show = showById(ep.showId);
    // 封面同时受宽高限制：矮屏（如 360×640）只按宽度算会把底部控件挤出屏幕。
    // 矮屏（高度不到 700，如 360×640）：封面再小一点、声波矮一点，给声波进度让出位置。
    final compact = media.size.height < 700;
    final coverSize =
        (math.min(media.size.width - 64, media.size.height * 0.38) - (compact ? 16 : 0)).clamp(160.0, 360.0);
    const muted = Color(0xB3F4F4F5);
    // 播放键颜色：封面主色（示例节目没有封面图，用封面图形的前景色）；取不到就是原来的白色。
    final url = show.imageUrl;
    final accent = url == null ? show.coverFg : ref.watch(coverAccentProvider(url)).valueOrNull;
    final playBg = accent == null ? kPlayerText : buttonColorFrom(accent);
    final playFg = accent == null ? const Color(0xFF111113) : onButtonColor(playBg);

    return Scaffold(
      backgroundColor: kPlayerBg,
      body: Stack(
        children: [
          Positioned.fill(child: CoverBackdrop(show: show)),
          Positioned.fill(
            child: GestureDetector(
              // 下滑收起。
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) > 300) context.pop();
              },
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, media.padding.top, 20, media.padding.bottom + 24),
                child: Column(
                  children: [
                    Row(
                      children: [
                        TapIcon(
                            icon: Icons.keyboard_arrow_down_rounded,
                            size: 30,
                            color: kPlayerText,
                            label: s.collapse,
                            onTap: () => context.pop()),
                        const Spacer(),
                        Container(
                            width: 36,
                            height: 5,
                            decoration:
                                BoxDecoration(color: const Color(0x47F4F4F5), borderRadius: BorderRadius.circular(3))),
                        const Spacer(),
                        TapIcon(
                            icon: Icons.more_horiz_rounded,
                            color: kPlayerText,
                            label: s.more,
                            onTap: () => showEpisodeActions(context, ref, ep, immersive: true)),
                      ],
                    ),
                    const Spacer(),
                    // 双击封面播放 / 暂停（不支持左右滑切集）；暂停时封面缩到 0.92。
                    CoverGestures(
                      playing: np.playing,
                      pausedScale: 0.92,
                      onToggle: player.toggle,
                      child: Cover(show: show, size: coverSize, radius: 28, showTitle: true, shadow: true),
                    ),
                    SizedBox(
                      height: 48,
                      child: Center(
                        child: AnimatedOpacity(
                          opacity: np.boosting ? 1 : 0,
                          duration: Motion.state,
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: kPlayerAccent, borderRadius: BorderRadius.circular(16)),
                            child: Text(s.boosting,
                                style: const TextStyle(
                                    color: Color(0xFF1A0E08), fontSize: 13, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 标题点了看单集详情，节目名点了进节目页（都叠在播放页上）。
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => openEpisode(context, ep.id),
                            child: Text(ep.fullTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleLarge?.copyWith(color: kPlayerText, fontSize: 24)),
                          ),
                          const SizedBox(height: 2),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => openShow(context, show.id),
                            child: Text(show.title, style: context.text.bodyMedium?.copyWith(color: muted)),
                          ),
                          const SizedBox(height: 20),
                          // 声波进度：听过的部分用封面主色，章节处有分隔线。
                          WaveSeekBar(
                            value: np.progress,
                            onChanged: player.seekFraction,
                            seed: ep.id,
                            semanticLabel: formatClock(np.position),
                            playedColor: playBg,
                            height: compact ? 34 : WaveSeekBar.defaultHeight,
                            chapters: [
                              if (np.duration > Duration.zero)
                                for (final c in ep.chapters) c.start.inMilliseconds / np.duration.inMilliseconds,
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(formatClock(np.position), style: _clock),
                              // 有章节时中间显示当前章节名。
                              Expanded(
                                child: ep.chapters.isEmpty
                                    ? const SizedBox.shrink()
                                    : Text(
                                        '${np.chapterIndex + 1}/${ep.chapters.length} · ${ep.chapters[np.chapterIndex].title}',
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _clock.copyWith(color: const Color(0xD9F4F4F5)),
                                      ),
                              ),
                              Text(formatClock(-np.remaining), style: _clock),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _TextControl(
                          label: '${np.effectiveSpeed}×',
                          semantics: s.speed,
                          onTap: player.cycleSpeed,
                        ),
                        _RoundControl(
                            semantics: s.back15,
                            onTap: () => player.skip(-15),
                            child: const SkipIcon(seconds: -15, color: kPlayerText)),
                        Semantics(
                          button: true,
                          label: np.playing ? s.pause : s.play,
                          hint: s.longPressHint,
                          child: GestureDetector(
                            onTap: player.toggle,
                            // 长按临时 2×，松开恢复。
                            onLongPressStart: (_) => player.startBoost(),
                            onLongPressEnd: (_) => player.endBoost(),
                            child: AnimatedScale(
                              scale: np.boosting ? 0.94 : 1,
                              duration: Motion.tap,
                              // 载入 / 缓冲时外圈转一圈，让人知道已经在加载了。
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 400),
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      color: playBg,
                                      shape: BoxShape.circle,
                                      boxShadow: accent == null
                                          ? null
                                          : [
                                              BoxShadow(
                                                  color: playBg.withValues(alpha: 0.35),
                                                  blurRadius: 28,
                                                  offset: const Offset(0, 10))
                                            ],
                                    ),
                                    child: Icon(np.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                        size: 38, color: playFg),
                                  ),
                                  if (np.playing && np.buffering)
                                    const SizedBox(
                                      width: 90,
                                      height: 90,
                                      child: CircularProgressIndicator(strokeWidth: 2.5, color: kPlayerAccent),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _RoundControl(
                            semantics: s.fwd30,
                            onTap: () => player.skip(30),
                            child: const SkipIcon(seconds: 30, color: kPlayerText)),
                        _RoundControl(
                          semantics: s.chapters,
                          onTap: () => showChaptersSheet(context),
                          child: const Icon(Icons.format_list_bulleted_rounded, color: muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _clock = TextStyle(
    color: Color(0xA6F4F4F5),
    fontSize: 12,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({required this.child, required this.onTap, required this.semantics});
  final Widget child;
  final VoidCallback onTap;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(width: 56, height: 56, child: Center(child: child)),
      ),
    );
  }
}

class _TextControl extends StatelessWidget {
  const _TextControl({required this.label, required this.onTap, required this.semantics});
  final String label;
  final VoidCallback onTap;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 56,
          height: 44,
          alignment: Alignment.center,
          child:
              Text(label, style: const TextStyle(color: Color(0xD9F4F4F5), fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

/// 章节与倍速面板（丰富模式深色）。
Future<void> showChaptersSheet(BuildContext context) {
  final block = context.colors.block;
  return showModalBottomSheet<void>(
    context: popupContext(context),
    backgroundColor: block ? const Color(0xFF1F1A26) : const Color(0xFF17171A),
    barrierColor: const Color(0x8C080A0C),
    isScrollControlled: true,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(block ? 40 : Radii.sheet))),
    builder: (_) => const _ChaptersSheet(),
  );
}

class _ChaptersSheet extends ConsumerWidget {
  const _ChaptersSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final chapters = np.episode?.chapters ?? const [];
    final skipIntro = ref.watch(settingsProvider.select((x) => x.skipIntroSeconds));
    final sleep = ref.watch(sleepTimerProvider);
    final sleepLeft = sleep.remainingMinutes(DateTime.now());
    const text = Color(0xFFF4F4F5);
    const muted = Color(0xFFA1A1AA);
    final accent = context.colors.block ? BlockTone.sun.light : kPlayerAccent;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(color: const Color(0x40F4F4F5), borderRadius: BorderRadius.circular(3))),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(s.speed, style: context.text.titleSmall?.copyWith(color: text))),
                Text(s.longPressHint,
                    style: context.text.bodySmall?.copyWith(color: muted, fontWeight: FontWeight.w400)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: const Color(0xFF222226), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  for (final sp in kSpeeds)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => player.setSpeed(sp),
                        child: AnimatedContainer(
                          duration: Motion.state,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: np.speed == sp ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text('$sp×',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: np.speed == sp ? const Color(0xFF1A0E08) : const Color(0xFFD4D4D8),
                              )),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SheetOption(
                    label: s.skipIntro,
                    value: skipIntro > 0 ? s.seconds(skipIntro) : s.offLong,
                    valueColor: skipIntro > 0 ? accent : muted,
                    onTap: ref.read(settingsProvider.notifier).cycleSkipIntro,
                  ),
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: _SheetOption(
                    label: s.sleepTimer,
                    value: sleep.endOfEpisode
                        ? s.sleepEndOfEpisode
                        : sleepLeft != null
                            ? s.remaining(sleepLeft)
                            : s.offLong,
                    valueColor: sleep.active ? accent : muted,
                    onTap: ref.read(sleepTimerProvider.notifier).cycle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(s.chapters, style: context.text.titleSmall?.copyWith(color: text))),
                if (np.episode != null && chapters.isNotEmpty)
                  Text(s.chaptersSummary(chapters.length, np.episode!.duration.inMinutes),
                      style: context.text.bodySmall?.copyWith(color: muted, fontWeight: FontWeight.w400)),
              ],
            ),
            const SizedBox(height: 8),
            // RSS 单集大多不带章节：给一句说明，不显示「0 个章节」。
            if (chapters.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.l),
                child: Text(s.noChapters, style: context.text.bodyMedium?.copyWith(color: muted)),
              ),
            for (var i = 0; i < chapters.length; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  player.jumpToChapter(i);
                  Navigator.of(context).pop();
                },
                child: Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: np.chapterIndex == i ? accent.withAlpha(0x1F) : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: Text(formatClock(chapters[i].start),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: np.chapterIndex == i ? accent : muted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            )),
                      ),
                      Expanded(
                        child: Text(chapters[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: np.chapterIndex == i ? FontWeight.w800 : FontWeight.w500,
                              color: np.chapterIndex == i ? accent : (i < np.chapterIndex ? muted : text),
                            )),
                      ),
                      if (np.chapterIndex == i) ...[
                        const SizedBox(width: Space.s),
                        _EqBars(playing: np.playing),
                      ],
                      const SizedBox(width: Space.m),
                      Text(
                        _chapterLength(chapters, i, np.episode!.duration),
                        style: const TextStyle(
                          fontSize: 13,
                          color: muted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 章节时长：到下一章开始（最后一章到单集结束），显示为 m:ss。
String _chapterLength(List<Chapter> chapters, int i, Duration total) {
  final end = i + 1 < chapters.length ? chapters[i + 1].start : total;
  final d = end - chapters[i].start;
  return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// 面板里的设置项：左侧名称，右侧当前值。
/// 面板里的设置项：左侧名称，右侧当前值；点一下切换到下一个值。
class _SheetOption extends StatelessWidget {
  const _SheetOption({required this.label, required this.value, required this.valueColor, required this.onTap});
  final String label;
  final String value;
  final Color valueColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = context.text.labelLarge?.copyWith(fontWeight: FontWeight.w600);
    return Semantics(
      button: true,
      label: '$label $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: const Color(0xFF222226), borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Expanded(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: style?.copyWith(color: kPlayerText))),
              Text(value, style: style?.copyWith(color: valueColor)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 正在播放章节的三根跳动音量条；暂停时静止。
class _EqBars extends StatefulWidget {
  const _EqBars({required this.playing});
  final bool playing;

  @override
  State<_EqBars> createState() => _EqBarsState();
}

class _EqBarsState extends State<_EqBars> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.playing) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(_EqBars old) {
    super.didUpdateWidget(old);
    if (widget.playing && !_ctrl.isAnimating) _ctrl.repeat();
    if (!widget.playing) _ctrl.stop();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var k = 0; k < 3; k++) ...[
              if (k > 0) const SizedBox(width: 2),
              Container(
                width: 3,
                // 每根错开 1/3 周期，在 35%–100% 高度之间起伏。
                height: 16 * (0.35 + 0.65 * (0.5 - 0.5 * math.cos(2 * math.pi * (_ctrl.value + k / 3)))),
                decoration: BoxDecoration(
                    color: context.colors.block ? BlockTone.sun.light : kPlayerAccent,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
