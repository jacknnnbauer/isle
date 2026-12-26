import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../platform.dart';
import 'redirects.dart';

enum DlStatus { queued, running, done, failed, canceled }

/// 下载任务的元数据：随任务一起交给下载器，App 被杀后恢复时用它重建记录。
@immutable
class DlMeta {
  const DlMeta({required this.episodeId, required this.showId, required this.filename, required this.auto});

  final String episodeId;
  final String showId;
  final String filename;

  /// 自动下载的（受「每个节目保留 3 集」限制）；手动下载的不受限制。
  final bool auto;

  String encode() => jsonEncode({'e': episodeId, 's': showId, 'f': filename, 'a': auto});

  static DlMeta? decode(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return DlMeta(
          episodeId: j['e'] as String, showId: j['s'] as String, filename: j['f'] as String, auto: j['a'] as bool);
    } on Object {
      return null;
    }
  }
}

@immutable
class DlUpdate {
  const DlUpdate(this.meta, this.status, {this.progress, this.bytes});
  final DlMeta meta;
  final DlStatus status;

  /// 0..1；未知为 null。
  final double? progress;

  /// 完成时的文件大小。
  final int? bytes;
}

/// 下载器。实现用 background_downloader（App 在后台或被杀后仍能继续）；测试里换成假的。
abstract interface class Downloader {
  Stream<DlUpdate> get updates;

  /// 本地文件的绝对路径（下载完成后用它播放）。
  String pathFor(String filename);

  Future<void> enqueue(String url, DlMeta meta, {required bool wifiOnly});
  Future<void> cancel(String episodeId);
  Future<void> deleteFile(String filename);
}

/// 单集文件的扩展名取自音频地址（iOS 播放本地文件依赖扩展名判断格式），默认 .mp3。
String audioFilename(String episodeId, String url) {
  final ext = RegExp(r'\.(mp3|m4a|aac|ogg|opus|wav)$', caseSensitive: false).firstMatch(Uri.tryParse(url)?.path ?? '');
  return '$episodeId.${ext?.group(1)?.toLowerCase() ?? 'mp3'}';
}

class BackgroundDownloader implements Downloader {
  BackgroundDownloader._(this._dir);

  /// 存放单集的目录：App Support 下的 episodes（iOS 上不进 iCloud 备份）。
  final String _dir;
  final _updates = StreamController<DlUpdate>.broadcast();
  final _resolving = <String>{};
  static const _subdir = 'episodes';

  static Future<BackgroundDownloader> create() async {
    final support = await getApplicationSupportDirectory();
    final d = BackgroundDownloader._('${support.path}${Platform.pathSeparator}$_subdir');
    FileDownloader().updates.listen(d._onUpdate);
    // 恢复 App 被挂起 / 被杀期间的任务，并开启任务记录。
    await FileDownloader().start();
    return d;
  }

  @override
  Stream<DlUpdate> get updates => _updates.stream;

  @override
  String pathFor(String filename) => '$_dir${Platform.pathSeparator}$filename';

  @override
  Future<void> enqueue(String url, DlMeta meta, {required bool wifiOnly}) async {
    var source = url;
    if (isDesktop) {
      // 电脑上的下载组件最多跟 5 次跳转，先替它走到底。手机用系统的下载，没有这个问题。
      _resolving.add(meta.episodeId);
      source = await resolveRedirects(url);
      if (!_resolving.remove(meta.episodeId)) return; // 这期间取消了
    }
    await FileDownloader().enqueue(DownloadTask(
      taskId: meta.episodeId,
      url: source,
      filename: meta.filename,
      directory: _subdir,
      baseDirectory: BaseDirectory.applicationSupport,
      updates: Updates.statusAndProgress,
      requiresWiFi: wifiOnly,
      retries: 3,
      allowPause: true,
      metaData: meta.encode(),
    ));
  }

  @override
  Future<void> cancel(String episodeId) async {
    _resolving.remove(episodeId);
    await FileDownloader().cancelTaskWithId(episodeId);
  }

  @override
  Future<void> deleteFile(String filename) async {
    final f = File(pathFor(filename));
    if (await f.exists()) await f.delete();
  }

  void _onUpdate(TaskUpdate u) {
    final meta = DlMeta.decode(u.task.metaData);
    if (meta == null) return;
    switch (u) {
      case TaskStatusUpdate(:final status):
        final s = switch (status) {
          TaskStatus.enqueued || TaskStatus.waitingToRetry || TaskStatus.paused => DlStatus.queued,
          TaskStatus.running => DlStatus.running,
          TaskStatus.complete => DlStatus.done,
          TaskStatus.canceled => DlStatus.canceled,
          TaskStatus.failed || TaskStatus.notFound => DlStatus.failed,
        };
        int? bytes;
        if (s == DlStatus.done) {
          final f = File(pathFor(meta.filename));
          bytes = f.existsSync() ? f.lengthSync() : null;
        }
        _updates.add(DlUpdate(meta, s, bytes: bytes));
      case TaskProgressUpdate(:final progress):
        // 负数是状态码（取消、失败等），只转发真正的进度。
        if (progress >= 0) _updates.add(DlUpdate(meta, DlStatus.running, progress: progress));
    }
  }
}
