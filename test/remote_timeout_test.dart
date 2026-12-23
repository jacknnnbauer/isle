import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:podcast_app/data/remote.dart';

const _rss = '<rss version="2.0"><channel><title>慢节目</title>'
    '<item><title>一集</title><guid>1</guid><enclosure url="https://a.test/1.mp3"/></item></channel></rss>';

/// 把正文切成 [chunks] 块，每块间隔 [gap] 发出；[stallAfter] 块之后停住不再发送。
Remote _remote({required Duration gap, int chunks = 10, int? stallAfter}) {
  final bytes = utf8.encode(_rss);
  final size = (bytes.length / chunks).ceil();
  return Remote(
    MockClient.streaming((req, _) async {
      final ctrl = StreamController<List<int>>();
      () async {
        for (var i = 0; i < chunks; i++) {
          if (stallAfter != null && i >= stallAfter) return; // 卡住：既不发数据也不结束
          await Future<void>.delayed(gap);
          final end = (i + 1) * size > bytes.length ? bytes.length : (i + 1) * size;
          ctrl.add(bytes.sublist(i * size, end));
        }
        await ctrl.close();
      }();
      return http.StreamedResponse(ctrl.stream, 200);
    }),
    timeout: const Duration(milliseconds: 200),
  );
}

void main() {
  test('慢但一直在传：总耗时超过时限也能成功', () async {
    // 10 块 × 100ms ≈ 1 秒，远超 200ms 时限，但每次间隔都在时限内
    final r = await _remote(gap: const Duration(milliseconds: 100)).fetchFeed('https://a.test/rss');
    expect(r.feed.show.title, '慢节目');
  });

  test('传到一半卡住：报请求超时', () async {
    final remote = _remote(gap: const Duration(milliseconds: 50), stallAfter: 3);
    expect(remote.fetchFeed('https://a.test/rss'), throwsA(isA<NetworkException>()));
  });

  test('HTTP 错误码照常报出', () async {
    final remote = Remote(MockClient((_) async => http.Response('gone', 410)));
    expect(
      remote.fetchFeed('https://a.test/rss'),
      throwsA(isA<NetworkException>().having((e) => e.message, 'message', 'HTTP 410')),
    );
  });
}
