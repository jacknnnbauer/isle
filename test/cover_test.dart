import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:podcast_app/data/cover_cache.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/rss.dart';
import 'package:podcast_app/data/site_icon.dart';
import 'package:podcast_app/widgets/cover.dart';

Uint8List _png(int w, int h) => Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, ...'IHDR'.codeUnits, //
      w >> 24, w >> 16, w >> 8, w, h >> 24, h >> 16, h >> 8, h, 8, 6, 0, 0, 0, 0, 0, 0,
    ]);

void main() {
  test('封面下载：404 的错误页立刻断开（留着不读会一直占 CPU），短时间内不再请求', () async {
    var requests = 0, closed = false;
    final body = StreamController<List<int>>(onCancel: () => closed = true);
    final service = CoverFileService(MockClient.streaming((_, __) async {
      requests++;
      return http.StreamedResponse(body.stream, 404, headers: {'content-type': 'text/html'});
    }));
    await expectLater(service.get('https://a.test/x.png'), throwsException);
    expect(closed, isTrue);
    await expectLater(service.get('https://a.test/x.png'), throwsException);
    expect(requests, 1);
  });

  test('网站图标：按大小排，矢量图不要，相对地址补全', () {
    final icons = siteIcons('''
<link rel="shortcut icon" href="/favicon.ico"><link rel='icon' sizes="32x32 192x192" href='//cdn.test/192.png?a=1&amp;b=2'>
<link rel="icon" href="logo.svg"><link rel="stylesheet" href="icon.css"><LINK href=/touch.png rel=apple-touch-icon>''',
        Uri.parse('https://a.test/'));
    expect(icons.map((u) => '$u'), [
      'https://cdn.test/192.png?a=1&b=2',
      'https://a.test/touch.png',
      'https://a.test/apple-touch-icon.png',
      'https://a.test/favicon.ico',
    ]);
  });

  test('图片大小', () {
    expect(imageSize(_png(1200, 630)), (1200, 630));
    expect(isUsableIcon((1200, 630)), isFalse); // 横图裁成方形只剩几个字母
    expect(isUsableIcon((32, 32)), isFalse);
    expect(isUsableIcon((180, 180)), isTrue);
    expect(imageSize(Uint8List.fromList(utf8.encode('<!DOCTYPE html><html><head></head></html>'))), isNull);
  });

  group('核对封面', () {
    Remote remote(Map<String, Object> server) => Remote(MockClient((req) async => switch (server['${req.url}']) {
          final Uint8List b => http.Response.bytes(b, 200),
          final String s => http.Response(s, 200),
          _ => http.Response('x', 404),
        }));
    final show = previewShow(feedUrl: 'https://a.test/rss', title: 'A', imageUrl: 'https://a.test/small.png');
    Future<({String? url})?> find(Map<String, Object> server, {bool site = true}) =>
        remote(server).findArtwork(site ? parseFeed(_feed, feedUrl: 'https://a.test/rss').show : show);

    test('自己的图够清楚就不动', () async {
      expect(await find({'https://a.test/small.png': _png(600, 600)}), (url: 'https://a.test/small.png'));
    });
    test('太小：换成网站的高清图标，1 像素的假图标跳过', () async {
      expect(
          await find({
            'https://a.test/small.png': _png(32, 32),
            'https://a.test/':
                '<link rel="apple-touch-icon" href="/fake.png"><link rel="icon" sizes="152x152" href="/i.png">',
            'https://a.test/fake.png': _png(1, 1),
            'https://a.test/i.png': _png(152, 152),
          }),
          (url: 'https://a.test/i.png'));
    });
    test('都没有：用占位封面', () async {
      expect(await find({'https://a.test/small.png': _png(250, 40)}), (url: null));
      expect(await find({}, site: false), (url: null));
    });
  });

  test('占位封面上的字', () {
    expect(coverLetter('The New Yorker'), 'N');
    expect(coverLetter('《少数派》'), '少');
    expect(coverLetter('The'), 'T');
    expect(coverLetter('…'), '♪');
  });
}

const _feed = '<rss><channel><title>A</title><link>https://a.test/blog</link>'
    '<image><url>https://a.test/small.png</url></image></channel></rss>';
