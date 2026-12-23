import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/artwork.dart';
import '../data/models.dart';
import '../theme/tokens.dart';

/// 播放页背景和播放键的颜色取自封面。正式运行为 true；自动测试里没有网络图片，跳过取图。
bool extractCoverColors = true;

/// 从 RGBA 像素里挑封面的「主色」：按色相分 12 组，按饱和度 × 亮度加权，取分量最大的一组的平均色。
/// 封面基本是黑白灰（没有像样的彩色）时返回 null。
Color? pickAccent(Uint8List rgba) {
  final weight = List<double>.filled(12, 0);
  final r = List<double>.filled(12, 0), g = List<double>.filled(12, 0), b = List<double>.filled(12, 0);
  var total = 0.0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final c = HSVColor.fromColor(Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]));
    total += 1;
    if (c.saturation < 0.25 || c.value < 0.25) continue;
    final w = c.saturation * c.value;
    final k = (c.hue / 30).floor() % 12;
    weight[k] += w;
    r[k] += rgba[i] * w;
    g[k] += rgba[i + 1] * w;
    b[k] += rgba[i + 2] * w;
  }
  var best = 0;
  for (var k = 1; k < 12; k++) {
    if (weight[k] > weight[best]) best = k;
  }
  // 彩色部分太少（不到画面的 4%）：当作黑白封面。
  if (total == 0 || weight[best] < total * 0.04) return null;
  final w = weight[best];
  return Color.fromARGB(255, (r[best] / w).round(), (g[best] / w).round(), (b[best] / w).round());
}

/// 让主色在深色背景上做按钮也醒目：饱和度至少 0.45，亮度落在 0.55～0.72。
Color buttonColorFrom(Color c) {
  final h = HSLColor.fromColor(c);
  return h
      .withSaturation(h.saturation < 0.45 ? 0.45 : h.saturation)
      .withLightness(h.lightness.clamp(0.55, 0.72))
      .toColor();
}

/// 按钮上的图标颜色：浅色按钮用深色图标，否则用白色。
Color onButtonColor(Color c) => c.computeLuminance() > 0.4 ? const Color(0xFF111113) : Colors.white;

/// 节目封面的主色（按封面地址缓存）；取不到为 null。
final coverAccentProvider = FutureProvider.family<Color?, String>((ref, url) async {
  if (!extractCoverColors) return null;
  final provider = ResizeImage(CachedNetworkImageProvider(sizedArtwork(url, 100)), width: 32, height: 32);
  final image = await _resolve(provider);
  if (image == null) return null;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data == null ? null : pickAccent(data.buffer.asUint8List());
});

Future<ui.Image?> _resolve(ImageProvider provider) {
  final done = Completer<ui.Image?>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      if (!done.isCompleted) done.complete(info.image.clone());
      stream.removeListener(listener);
    },
    onError: (_, __) {
      if (!done.isCompleted) done.complete(null);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  return done.future.timeout(const Duration(seconds: 8), onTimeout: () => null);
}

/// 播放页背景：封面放大、模糊，再从上到下压暗，每个节目都带着自己的颜色。
/// 没有封面图（示例节目）时用封面的底色做渐变。单独一层 RepaintBoundary：进度每半秒刷新时不重画背景。
class CoverBackdrop extends StatelessWidget {
  const CoverBackdrop({super.key, required this.show});
  final Show show;

  @override
  Widget build(BuildContext context) {
    final url = show.imageUrl;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [show.coverBg, Color.lerp(show.coverBg, kPlayerBg, 0.5)!, kPlayerBg],
        ),
      ),
    );
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: kPlayerBg),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: KeyedSubtree(
              key: ValueKey(url ?? show.id),
              child: url == null || !extractCoverColors
                  ? fallback
                  : ClipRect(
                      child: ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40, tileMode: TileMode.clamp),
                        child: Transform.scale(
                          scale: 1.25,
                          // 只解码很小的一张，放大后本来就是糊的，再加模糊既柔和又省事。
                          child: Image(
                            image: ResizeImage(CachedNetworkImageProvider(sizedArtwork(url, 100)), width: 48),
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => fallback,
                            frameBuilder: (_, child, frame, sync) => frame == null && !sync ? fallback : child,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          // 渐暗：顶部压一点（状态栏和按钮看得清），中间透出封面颜色，底部压深（标题、进度、按钮看得清）。
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.32, 0.62, 1],
                colors: [Color(0x66050A14), Color(0x33050A14), Color(0xB3050A14), Color(0xEB050A14)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
