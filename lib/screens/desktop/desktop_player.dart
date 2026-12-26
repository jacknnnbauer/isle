import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sample_data.dart';
import '../../router.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../state/tones.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/now_playing_panel.dart';

/// 展开动画放完了，大播放页交给路由里的那一层显示；动画进行中由外框显示（[DesktopFrame]）。
final bigPlayerSettledProvider = StateProvider<bool>((_) => false);

/// 两边显示的是同一个大播放页，搬过去时花边接着转。
final bigPlayerKey = GlobalKey();

/// 路由里 /player 的位置。
class DesktopPlayerSlot extends ConsumerWidget {
  const DesktopPlayerSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(bigPlayerSettledProvider) ? DesktopPlayerPage(key: bigPlayerKey) : const SizedBox.expand();
}

/// 电脑版的大播放页：铺满整个窗口，左边封面，右边标题、控制和待播。
/// [enter] 从 0 到 1：封面从 [from]（播放条上封面的位置）飞到左半边，文字随后浮上来。
class DesktopPlayerPage extends ConsumerWidget {
  const DesktopPlayerPage({super.key, this.enter = kAlwaysCompleteAnimation, this.from});
  final Animation<double> enter;
  final Rect? from;

  Widget _fly(Size size, double art, Widget child) => AnimatedBuilder(
        animation: enter,
        child: child,
        builder: (_, child) {
          final t = enter.value, start = from;
          final move = start == null ? Offset.zero : (start.center - Offset(size.width / 4, size.height / 2)) * (1 - t);
          final scale = start == null ? 1.0 : (start.shortestSide / art) * (1 - t) + t;
          return Transform.translate(offset: move, child: Transform.scale(scale: scale, child: child));
        },
      );

  Widget _rise(Widget child) => AnimatedBuilder(
        animation: enter,
        child: child,
        builder: (_, child) {
          final t = ((enter.value - 0.45) / 0.55).clamp(0.0, 1.0);
          return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 36 * (1 - t)), child: child));
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final (ep, playing, chapter) =
        ref.watch(playerProvider.select((p) => (p.episode, p.playing, p.episode == null ? 0 : p.chapterIndex)));
    if (ep == null) return Scaffold(backgroundColor: context.colors.bg);
    final show = showById(ep.showId);
    final tone = toneOf(ref, show);
    final size = MediaQuery.sizeOf(context);
    final art = math.min(size.width * 0.42, size.height * 0.74);
    final small = size.height < 720 || size.width < 1100;
    final router = ref.read(routerProvider);
    return Scaffold(
      body: AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          curve: Motion.curve,
          color: tone.of(context),
          child: Stack(
            children: [
              Positioned.fill(
                child: Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: _fly(
                          size,
                          art,
                          Swap(
                            id: show.id,
                            scale: true,
                            child: FlowerCover(show: show, tone: tone, size: art, playing: playing),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _rise(Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(8, 24, 48, 24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 620),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Clickable(
                                  onTap: () => router.go('/episode/${Uri.encodeComponent(ep.id)}'),
                                  child: Swap(
                                    id: ep.id,
                                    child: Text(ep.fullTitle,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: blockText(small ? 32 : 42, color: tone.on, height: 1.14)),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Clickable(
                                  onTap: () => router.go('/show/${show.id}'),
                                  child: Text(show.title,
                                      style: context.text.bodyLarge
                                          ?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w700)),
                                ),
                                const SizedBox(height: 14),
                                SeekBlock(tone: tone),
                                if (ep.chapters.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text('${chapter + 1}/${ep.chapters.length} · ${ep.chapters[chapter].title}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.labelLarge
                                          ?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                                ],
                                const SizedBox(height: 18),
                                SizedBox(width: 460, child: TransportRow(tone: tone, height: small ? 72 : 84)),
                                const SizedBox(height: 8),
                                PlayerTools(tone: tone, episode: ep),
                                const SizedBox(height: 14),
                                QueueList(tone: tone, limit: small ? 2 : 3),
                              ],
                            ),
                          ),
                        ),
                      )),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                top: 12,
                child: _rise(TapIcon(
                    icon: Icons.keyboard_arrow_down_rounded,
                    size: 34,
                    color: tone.on,
                    label: s.collapse,
                    onTap: () {
                      if (router.canPop()) {
                        router.pop();
                      } else {
                        router.go('/');
                      }
                    })),
              ),
            ],
          )),
    );
  }
}
