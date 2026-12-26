/// 给没有像样封面的订阅源找图标：从网站首页的 <link rel="icon"> 里挑，按图片的真实大小判断能不能用。
/// 只做解析，不联网（联网在 remote.dart）。
library;

import 'dart:typed_data';

/// 图标至少要这么大：资料库里的封面有 200 多像素宽，再小就糊了。
const minIconSize = 120;

/// 现有的图够大、又接近方形，就不用另找。
bool isGoodCover((int, int)? size) => size != null && _short(size) >= 240 && isSquare(size);

bool isUsableIcon((int, int)? size) => size != null && _short(size) >= minIconSize && isSquare(size);

int _short((int, int) size) => size.$1 < size.$2 ? size.$1 : size.$2;

/// 长条的报头、分享用的横图，裁成方形只剩中间几个字母。
bool isSquare((int, int) size) => size.$1 <= size.$2 * 1.25 && size.$2 <= size.$1 * 1.25;

final _link = RegExp(r'<link\b[^>]*>', caseSensitive: false);
final _attribute = RegExp(r'''([\w-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''');

/// 首页里声明的图标地址，大的在前；最后补上约定俗成的 /apple-touch-icon.png。
List<Uri> siteIcons(String html, Uri page) {
  final found = <Uri, int>{};
  for (final m in _link.allMatches(html)) {
    final attrs = {
      for (final a in _attribute.allMatches(m[0]!)) a[1]!.toLowerCase(): a[2] ?? a[3] ?? a[4] ?? '',
    };
    final rel = (attrs['rel'] ?? '').toLowerCase().split(RegExp(r'\s+'));
    final touch = rel.any((r) => r.startsWith('apple-touch-icon'));
    if (!touch && !rel.contains('icon')) continue;
    final href = (attrs['href'] ?? '').replaceAll('&#038;', '&').replaceAll('&amp;', '&').trim();
    final uri = href.isEmpty ? null : Uri.tryParse(href);
    // 矢量图、写在网页里的图都显示不了。
    if (uri == null || uri.path.toLowerCase().endsWith('.svg') || uri.scheme == 'data') continue;
    final sizes = RegExp(r'(\d+)x\d+', caseSensitive: false)
        .allMatches(attrs['sizes'] ?? '')
        .map((s) => int.parse(s[1]!))
        .fold(0, (a, b) => a > b ? a : b);
    found.putIfAbsent(page.resolveUri(uri), () => sizes > 0 ? sizes : (touch ? 180 : 48));
  }
  found.putIfAbsent(page.resolve('/apple-touch-icon.png'), () => 170);
  return (found.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
}

/// 从图片开头读出宽高（PNG / JPEG / GIF / WebP / ICO）；认不出为 null。ICO 取里面最大的一张。
(int, int)? imageSize(Uint8List b) {
  if (b.length < 30) return null;
  final d = ByteData.sublistView(b);
  bool at(int i, String s) => i + s.length <= b.length && String.fromCharCodes(b, i, i + s.length) == s;
  if (d.getUint32(0) == 0x89504E47) return (d.getUint32(16), d.getUint32(20));
  if (at(0, 'GIF8')) return (d.getUint16(6, Endian.little), d.getUint16(8, Endian.little));
  if (at(0, 'RIFF') && at(8, 'WEBP')) {
    int u24(int i) => b[i] | b[i + 1] << 8 | b[i + 2] << 16;
    if (at(12, 'VP8X')) return (u24(24) + 1, u24(27) + 1);
    if (at(12, 'VP8L')) {
      final v = d.getUint32(21, Endian.little);
      return ((v & 0x3FFF) + 1, ((v >> 14) & 0x3FFF) + 1);
    }
    return (d.getUint16(26, Endian.little) & 0x3FFF, d.getUint16(28, Endian.little) & 0x3FFF);
  }
  if (d.getUint32(0) == 0x00000100) {
    var best = 0;
    for (var i = 0; i < d.getUint16(4, Endian.little) && 6 + i * 16 + 2 <= b.length; i++) {
      final w = b[6 + i * 16] == 0 ? 256 : b[6 + i * 16];
      if (w > best) best = w;
    }
    return best == 0 ? null : (best, best);
  }
  if (d.getUint16(0) == 0xFFD8) {
    var i = 2;
    while (i + 9 < b.length && b[i] == 0xFF) {
      final m = b[i + 1];
      if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
        return (d.getUint16(i + 7), d.getUint16(i + 5));
      }
      i += 2 + d.getUint16(i + 2);
    }
  }
  return null;
}
