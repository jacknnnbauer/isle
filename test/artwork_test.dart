import 'package:flutter_test/flutter_test.dart';

import 'package:podcast_app/data/artwork.dart';

/// 封面按尺寸取：Apple 封面改成对应档位的 WebP（几 KB～几十 KB），其他来源原样。
void main() {
  const apple = 'https://is1-ssl.mzstatic.com/image/thumb/Podcasts126/v4/57/ff/ae/57ffae55/mza_1436.png/600x600bb.jpg';

  test('Apple 封面按显示像素取最接近的档位，换成 WebP', () {
    expect(sizedArtwork(apple, 56 * 3), endsWith('/mza_1436.png/200x200bb.webp')); // 榜单小封面
    expect(sizedArtwork(apple, 148 * 3), endsWith('/600x600bb.webp')); // 推荐卡片 444px → 600 档
    expect(sizedArtwork(apple, 90), endsWith('/100x100bb.webp'));
    expect(sizedArtwork(apple, 2000), endsWith('/600x600bb.webp'), reason: '最大取 600');
  });

  test('不是 Apple 的封面原样返回', () {
    const rss = 'https://image.xyzcdn.net/FrYMqb37Wg_LA8aenDJJ8SFGsjea';
    expect(sizedArtwork(rss, 300), rss);
    expect(isAppleArtwork(rss), isFalse);
    expect(isAppleArtwork(null), isFalse);
    expect(isAppleArtwork(apple), isTrue);
  });
}
