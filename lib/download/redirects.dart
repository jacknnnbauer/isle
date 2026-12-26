import 'dart:async';
import 'dart:io';

/// 播客音频前面常套着好几层统计地址，一层层跳转才到真正的文件。
/// 浏览器一般跟 20 次，Dart 默认只跟 5 次（The Daily 要 6 次，2026-12-26）。
const maxAudioRedirects = 20;

/// 跟着跳转走到底，返回最后的地址；只看响应头，不下载内容。走不通时原样返回，交给下载器去报错。
Future<String> resolveRedirects(String url, {Duration timeout = const Duration(seconds: 30)}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    var at = Uri.parse(url);
    final request = await client.getUrl(at).timeout(timeout);
    request.maxRedirects = maxAudioRedirects;
    final response = await request.close().timeout(timeout);
    if (response.statusCode >= 400) return url;
    for (final hop in response.redirects) {
      at = at.resolveUri(hop.location);
    }
    return '$at';
  } on Exception {
    return url;
  } finally {
    client.close(force: true);
  }
}
