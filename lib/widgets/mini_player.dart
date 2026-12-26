import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sample_data.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../state/tones.dart';
import '../state/window.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'motion.dart';
import 'now_playing_panel.dart';
import 'window_bar.dart';

/// 迷你小窗：整个窗口就是节目的颜色，按住空白处拖动，双击或点右上角回到大窗口。
/// 大小要和 `windows/runner/flutter_window.cpp` 的 kMiniWidth / kMiniHeight 一致。
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  static const size = Size(400, 152);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (ep, playing) = ref.watch(playerProvider.select((p) => (p.episode, p.playing)));
    final show = ep == null ? null : showById(ep.showId);
    final tone = show == null ? BlockTone.lilac : toneOf(ref, show);
    void restore() => ref.read(windowProvider.notifier).setMini(false);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Motion.curve,
      color: tone.of(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          WindowDragArea(onDoubleTap: restore),
          Center(
            child: SizedBox.fromSize(
              size: size,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 8, 12),
                child: Row(
                  children: [
                    if (show != null)
                      IgnorePointer(
                        child: Swap(
                          id: show.id,
                          scale: true,
                          child: FlowerCover(show: show, tone: tone, size: 122, playing: playing),
                        ),
                      ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: IgnorePointer(
                                  child: Swap(
                                      id: ep?.id ?? '',
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(ep?.fullTitle ?? s.nothingPlaying,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: blockText(16, color: tone.on, height: 1.25)),
                                          if (show != null)
                                            Text(show.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: context.text.bodySmall
                                                    ?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                                        ],
                                      )),
                                ),
                              ),
                              TapIcon(
                                icon: Icons.open_in_full_rounded,
                                size: 18,
                                color: tone.on,
                                label: s.windowRestore,
                                onTap: restore,
                              ),
                            ],
                          ),
                          if (ep != null) ...[
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: SeekWave(tone: tone),
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: TransportRow(tone: tone, height: 42),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
