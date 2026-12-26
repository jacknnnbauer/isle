import 'dart:async';
import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 封面图的磁盘缓存。和图片库自带的一样，只是下载换成 [CoverFileService]。
class CoverCache extends CacheManager with ImageCacheManager {
  CoverCache() : super(Config(DefaultCacheManager.key, fileService: CoverFileService()));
}

/// 下载封面。图片库自带的下载遇到 404 会丢下响应不管：错误页有一两 MB 时连接一直空转，
/// 占住主线程，整个界面滑不动（2026-12-26 导入的订阅源里就有一个）。这里不是图片就马上断开。
class CoverFileService extends FileService {
  CoverFileService([http.Client? client])
      : _client = client ?? IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10));

  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  /// 读不到的地址先记着，列表来回滚时不反复请求。
  static const _retryAfter = Duration(minutes: 10);
  final _failed = <String, DateTime>{};

  @override
  Future<FileServiceResponse> get(String url, {Map<String, String>? headers}) async {
    final failedAt = _failed[url];
    if (failedAt != null && DateTime.now().difference(failedAt) < _retryAfter) {
      throw HttpException('封面读不到', uri: Uri.tryParse(url));
    }
    try {
      final request = http.Request('GET', Uri.parse(url))
        ..maxRedirects = 20
        ..headers.addAll(headers ?? const {});
      final response = await _client.send(request).timeout(_timeout);
      final type = response.headers['content-type'] ?? '';
      if (!const [200, 202, 304].contains(response.statusCode) || type.startsWith('text/')) {
        await response.stream.listen(null).cancel();
        throw HttpException('HTTP ${response.statusCode} $type', uri: request.url);
      }
      _failed.remove(url);
      return HttpGetResponse(response);
    } on Object {
      _failed[url] = DateTime.now();
      rethrow;
    }
  }
}
