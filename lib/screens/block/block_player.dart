import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../state/sleep_timer.dart';
import '../../state/tones.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/block_shapes.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/cover_gestures.dart';
import '../../widgets/download_button.dart';
import '../../widgets/item_actions.dart';
import '../rich/rich_player.dart' show showChaptersSheet;

/// 「色块」外观的播放页：整屏是这档节目的颜色，封面裁成圆放在花边里，播放时花边慢慢转。
/// 手势和 [RichPlayerPage] 一致：双击封面播放 / 暂停、下滑收起、长按播放键临时 2×。
class BlockPlayerPage extends ConsumerWidget {
  const BlockPlayerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final np = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final ep = np.episode;
    if (ep == null) return Scaffold(backgroundColor: context.colors.bg);
    final show = showById(ep.showId);
    final tone = toneOf(ref, show);
    final on = tone.on;
    final button = tone.button(context);
    final media = MediaQuery.of(context);
    final compact = media.size.height < 700;
    final art = math.min(media.size.width - 84, media.size.height * (compact ? 0.33 : 0.36)).clamp(150.0, 380.0);
    final sleeping = ref.watch(sleepTimerProvider.select((t) => t.active));
    final clock = (context.text.bodySmall ?? const TextStyle()).copyWith(
      color: on,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // -15 / +30 的底色：在节目色上压深一点。
    final side = Color.alphaBlend(const Color(0x2E0A0418), tone.of(context));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: tone == BlockTone.blue ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: tone.of(context),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 300) context.pop();
          },
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, media.padding.top, 12, media.padding.bottom + (compact ? 8 : 18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TapIcon(
                        icon: Icons.keyboard_arrow_down_rounded,
                        size: 32,
                        color: on,
                        label: s.collapse,
                        onTap: () => context.pop()),
                    // 长按播放键时提示正在 2×。
                    AnimatedScale(
                      scale: np.boosting ? 1 : 0,
                      duration: Motion.state,
                      curve: Curves.easeOutBack,
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: button, borderRadius: BorderRadius.circular(12)),
                        child: Text(s.boosting,
                            style: context.text.bodySmall?.copyWith(color: tone.onButton, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    TapIcon(
                        icon: Icons.more_horiz_rounded,
                        color: on,
                        label: s.more,
                        onTap: () => showEpisodeActions(context, ref, ep, immersive: true)),
                  ],
                ),
                const Spacer(),
                Center(
                  child: CoverGestures(
                    playing: np.playing,
                    pausedScale: 0.94,
                    onToggle: player.toggle,
                    child: SizedBox.square(
                      dimension: art,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Spinning(
                            active: np.playing,
                            child: Flower(size: art, color: tone.partner.of(context)),
                          ),
                          Cover(show: show, size: art * 0.75, circle: true),
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => openEpisode(context, ep.id),
                        child: Text(ep.fullTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: blockText(compact ? 23 : 29, color: on, height: 1.16)),
                      ),
                      SizedBox(height: compact ? 2 : 6),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => openShow(context, show.id),
                        child: Text(show.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyMedium?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                      ),
                      SizedBox(height: compact ? 2 : 10),
                      WavySeekBar(
                        value: np.progress,
                        playing: np.playing,
                        onChanged: player.seekFraction,
                        semanticLabel: formatClock(np.position),
                        color: button,
                        track: on.withValues(alpha: 0.28),
                        marks: [
                          if (np.duration > Duration.zero)
                            for (final ch in ep.chapters) ch.start.inMilliseconds / np.duration.inMilliseconds,
                        ],
                      ),
                      Row(
                        children: [
                          Text(formatClock(np.position), style: clock),
                          Expanded(
                            child: ep.chapters.isEmpty
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: Text(
                                      '${np.chapterIndex + 1}/${ep.chapters.length} · ${ep.chapters[np.chapterIndex].title}',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: clock,
                                    ),
                                  ),
                          ),
                          Text(formatClock(-np.remaining), style: clock),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 8 : 16),
                SizedBox(
                  height: compact ? 72 : 88,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 10,
                        child: _SideButton(
                            label: '-15',
                            semantics: s.back15,
                            color: side,
                            textColor: on,
                            left: true,
                            onTap: () => player.skip(-15)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 17,
                        child: MorphPlayButton(
                          height: compact ? 72 : 88,
                          iconSize: 48,
                          playing: np.playing,
                          buffering: np.buffering,
                          label: np.playing ? s.pause : s.play,
                          hint: s.longPressHint,
                          color: button,
                          iconColor: tone.onButton,
                          onTap: player.toggle,
                          onHoldStart: player.startBoost,
                          onHoldEnd: player.endBoost,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 10,
                        child: _SideButton(
                            label: '+30',
                            semantics: s.fwd30,
                            color: side,
                            textColor: on,
                            left: false,
                            onTap: () => player.skip(30)),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 4 : 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Semantics(
                      button: true,
                      label: s.speed,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: withTick(player.cycleSpeed),
                        child: SizedBox(
                          width: 56,
                          height: Space.minTap,
                          child: Center(child: Text(speedLabel(np.effectiveSpeed), style: blockText(17, color: on))),
                        ),
                      ),
                    ),
                    TapIcon(
                        icon: sleeping ? Icons.bedtime_rounded : Icons.bedtime_outlined,
                        color: on,
                        label: s.sleepTimer,
                        onTap: () => showSleepTimerSheet(context, ref, immersive: true)),
                    if (ep.audioUrl != null) DownloadButton(episode: ep, size: 24, tint: on),
                    TapIcon(
                        icon: Icons.format_list_bulleted_rounded,
                        color: on,
                        label: s.chapters,
                        onTap: () => showChaptersSheet(context)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// -15 / +30：外侧大圆角、内侧小圆角，和中间的播放键拼成一条；按下变色并缩一点。
class _SideButton extends StatefulWidget {
  const _SideButton({
    required this.label,
    required this.semantics,
    required this.color,
    required this.textColor,
    required this.left,
    required this.onTap,
  });
  final String label;
  final String semantics;
  final Color color;
  final Color textColor;
  final bool left;
  final VoidCallback onTap;

  @override
  State<_SideButton> createState() => _SideButtonState();
}

class _SideButtonState extends State<_SideButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final big = Radius.circular(_down ? 24 : 44);
    const small = Radius.circular(18);
    return Semantics(
      button: true,
      label: widget.semantics,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: Motion.state,
          curve: Motion.curve,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.horizontal(left: widget.left ? big : small, right: widget.left ? small : big),
          ),
          child: Text(widget.label, style: blockText(20, color: widget.textColor)),
        ),
      ),
    );
  }
}
