import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../data/artwork.dart';
import '../data/models.dart';
import '../theme/tokens.dart';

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
    final d = size * 0.72;
    final cx = (show.circleAt.x + 1) / 2 * size;
    final cy = (show.circleAt.y + 1) / 2 * size;
    final r = circle ? size / 2 : (radius ?? (size >= 140 ? Radii.cover : size * 0.25));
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
        child: Stack(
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
            // 有封面图时盖在占位色块上：加载中、加载失败都露出占位。
            if (show.imageUrl case final url?) Positioned.fill(child: _CoverImage(url: url, size: size)),
          ],
        ),
      ),
    );
  }
}

/// 封面图片是否走磁盘缓存。正式运行为 true；自动测试里关掉（测试环境没有磁盘缓存需要的插件）。
bool useCoverDiskCache = true;

/// 封面图片：按显示像素取合适尺寸（Apple 封面换成对应档位的 WebP），下载过的存在磁盘缓存里，
/// 下次打开 App 直接从本机读，不再重新下载（以前只缓存在内存，每次启动都要重下）。按显示尺寸解码，省内存。
class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url, required this.size});
  final String url;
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
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }
    return CachedNetworkImage(
      imageUrl: src,
      fit: BoxFit.cover,
      memCacheWidth: decodeWidth,
      fadeInDuration: Motion.state,
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => const SizedBox.shrink(),
      errorWidget: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}
