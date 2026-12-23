/// 封面图地址处理。
///
/// Apple 播客目录给的封面在 mzstatic.com 上，地址末尾就是尺寸和格式（如 `.../600x600bb.jpg`），
/// 可以直接改成需要的大小、换成 WebP：首页小封面按 300 WebP 取约 8KB，原来的 600 JPG 约 45KB。
/// 节目 RSS 自带的封面常是 250～330KB 的原图（2026-11-07 实测，个别要 3 秒以上），所以有 Apple 封面时优先用它。
library;

final _appleSize = RegExp(r'/\d+x\d+(bb|cc)?\.(jpg|jpeg|png|webp)$');

/// 是不是 Apple 播客目录的封面（能按尺寸取）。
bool isAppleArtwork(String? url) => url != null && url.contains('mzstatic.com') && _appleSize.hasMatch(url);

/// Apple 封面按显示需要的像素取最接近的档位（100 / 200 / 300 / 400 / 600），WebP 格式；
/// 其他来源的地址原样返回。
String sizedArtwork(String url, double pixels) {
  if (!isAppleArtwork(url)) return url;
  const buckets = [100, 200, 300, 400, 600];
  final n = buckets.firstWhere((b) => b >= pixels, orElse: () => buckets.last);
  return url.replaceFirst(_appleSize, '/${n}x${n}bb.webp');
}
