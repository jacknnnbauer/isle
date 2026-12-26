import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../data/artwork.dart';
import '../data/models.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';

/// 节目封面：占位色块（封面配色 + 大圆）之上盖真实封面图。
class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.show,
    required this.size,
    this.radius,
    this.showTitle = false,
    this.circle = false,
    this.shadow = false,
  });

  final Show show;
  final double size;
  final double? radius;
  final bool showTitle;
  final bool circle;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final r = circle ? size / 2 : (radius ?? (size >= 140 ? Radii.cover : size * 0.25));
    final letter = LetterCover(show: show, size: size);
    return Semantics(
      label: show.title,
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: show.coverBg,
          borderRadius: BorderRadius.circular(r),
          boxShadow: shadow ? Shadows.cover : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: switch (show.imageUrl) {
          final url? => _CoverImage(url: url, size: size, icon: show.artChecked, fallback: letter),
          // 示例节目：色块加大圆，上面写名字。
          null when show.feedUrl == null => _circle(),
          null => letter,
        },
      ),
    );
  }

  Widget _circle() {
    final d = size * 0.72;
    final cx = (show.circleAt.x + 1) / 2 * size;
    final cy = (show.circleAt.y + 1) / 2 * size;
    return Stack(
      children: [
        Positioned(
          left: cx - d / 2,
          top: cy - d / 2,
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(color: show.coverFg, shape: BoxShape.circle),
          ),
        ),
        if (showTitle && size >= 72)
          Positioned(
            left: size * 0.1,
            right: size * 0.1,
            bottom: size * 0.08,
            child: Text(
              show.title,
              maxLines: 2,
              style: TextStyle(
                color: show.coverFg,
                fontSize: (size * 0.12).clamp(12, 40).toDouble(),
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
          ),
      ],
    );
  }
}

/// 没有封面图的订阅源：一朵花边，中间是名字的第一个字。
class LetterCover extends StatelessWidget {
  const LetterCover({super.key, required this.show, required this.size});
  final Show show;
  final double size;

  @override
  Widget build(BuildContext context) {
    // 外面的卡片是节目自己的颜色（见 state/tones.dart），封面用和它搭配的那个，叠在一起分得开。
    final tone =
        (show.imageUrl == null ? nearestTone(show.coverBg) ?? nearestTone(show.coverFg) : null) ?? toneFromId(show.id);
    final bg = context.colors.block ? tone.partner.of(context) : show.coverBg;
    final flower = context.colors.block ? const Color(0xFFFFFBF0) : show.coverFg;
    final ink = context.colors.block ? kInk : show.coverBg;
    return ColoredBox(
      color: bg,
      child: Center(
        child: Flower(
          size: size * 0.74,
          color: flower,
          child: Text(
            coverLetter(show.title),
            textScaler: TextScaler.noScaling,
            style: blockText(size * 0.4, color: ink, height: 1),
          ),
        ),
      ),
    );
  }
}

/// 名字里第一个有意义的字：跳过标点和开头的 The。
String coverLetter(String title) {
  final name = title.trim().replaceFirst(RegExp(r'^the\s+(?=\S)', caseSensitive: false), '');
  return RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(name)?[0]?.toUpperCase() ?? '♪';
}

/// 封面图片是否走磁盘缓存。正式运行为 true；自动测试里关掉（测试环境没有磁盘缓存需要的插件）。
bool useCoverDiskCache = true;

/// 封面图片：按显示像素取合适尺寸（Apple 封面换成对应档位的 WebP），下载过的存在磁盘缓存里，
/// 下次打开 App 直接从本机读，不再重新下载（以前只缓存在内存，每次启动都要重下）。按显示尺寸解码，省内存。
class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url, required this.size, required this.icon, required this.fallback});
  final String url;

  /// 是网站的图标，不一定正方形：完整放下，不裁掉边。
  final bool icon;

  /// 读不到图时显示。
  final Widget fallback;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pixels = size * MediaQuery.devicePixelRatioOf(context);
    final src = sizedArtwork(url, pixels);
    final decodeWidth = pixels.round();
    if (!useCoverDiskCache) {
      return Image.network(
        src,
        fit: BoxFit.cover,
        cacheWidth: decodeWidth,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return CachedNetworkImage(
      imageUrl: src,
      fit: BoxFit.cover,
      memCacheWidth: decodeWidth,
      fadeInDuration: Motion.state,
      fadeOutDuration: Duration.zero,
      // 除了 Apple 的封面，别的网站有的很慢、有的读不到，先放占位封面。
      placeholder: (_, __) => isAppleArtwork(url) ? const SizedBox.shrink() : fallback,
      errorWidget: (_, __, ___) => fallback,
      filterQuality: FilterQuality.medium,
      // 网站图标常是透明底，垫一层白，不然下面的颜色会透出来。
      imageBuilder: (_, image) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          image: DecorationImage(
              image: ResizeImage.resizeIfNeeded(decodeWidth, null, image),
              fit: icon ? BoxFit.contain : BoxFit.cover,
              filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}
