import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:podcast_app/download/redirects.dart';

void main() {
  test('音频地址跳转 7 次也能找到真正的文件；相对地址补全；读不到时原样返回', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((r) {
      final n = int.tryParse(r.uri.pathSegments.last);
      if (n == null) {
        r.response.statusCode = r.uri.path == '/a/file.mp3' ? 200 : 404;
      } else {
        r.response.statusCode = 302;
        r.response.headers.set('location', n < 7 ? '/a/${n + 1}' : 'file.mp3?x=1');
      }
      r.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    expect(await resolveRedirects('$base/a/1'), '$base/a/file.mp3?x=1');
    expect(await resolveRedirects('$base/gone.mp3'), '$base/gone.mp3');
  });
}
