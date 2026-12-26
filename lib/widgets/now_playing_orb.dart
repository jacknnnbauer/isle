import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/sample_data.dart';
import '../platform.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import 'cover.dart';
import 'glass.dart';

/// 底栏右侧的播放圈：进度环 + 小封面 + 播放状态。点击或上滑展开播放页，长按播放/暂停。
class NowPlayingOrb extends ConsumerWidget {
  const NowPlayingOrb({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final np = ref.watch(playerProvider);
    final simple = ref.watch(settingsProvider.select((s) => s.isSimple));
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final ep = np.episode;
    // 电脑版的外框一直显示正在播放，不再放播放圈。
    if (ep == null || isDesktop) return const SizedBox.shrink();

    final ringColor = simple ? c.textPrimary : (c.block ? c.glassActive : c.accent);
    final icon = np.playing ? Icons.pause_rounded : Icons.play_arrow_rounded;

    return Semantics(
      button: true,
      label: '${s.nowPlaying}：${ep.fullTitle}，${s.expandPlayer}',
      child: GestureDetector(
        onTap: () => context.push('/player'),
        onLongPress: () => ref.read(playerProvider.notifier).toggle(),
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -200) context.push('/player');
        },
        child: _OrbBase(
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(62, 62),
                painter: _RingPainter(np.progress, c.block ? const Color(0x40FFFFFF) : c.divider, ringColor),
              ),
              if (simple)
                (np.playing && np.buffering)
                    ? SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.textPrimary))
                    : Icon(icon, size: 22, color: c.textPrimary)
              else
                ClipOval(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Cover(show: showById(ep.showId), size: 44, circle: true),
                        Container(color: const Color(0x33000000)),
                        // 载入 / 缓冲时中间转圈。
                        if (np.playing && np.buffering)
                          const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        else
                          Icon(icon, size: 20, color: Colors.white),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 播放圈的底：经典外观是液态玻璃，色块外观是和底栏同色的实心圆。
class _OrbBase extends StatelessWidget {
  const _OrbBase({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!c.block) return Glass(width: 64, height: 64, radius: 32, child: child);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(color: c.glass, shape: BoxShape.circle),
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.track, this.color);
  final double progress;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const radius = 27.0;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = track;
    canvas.drawCircle(center, radius, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}
