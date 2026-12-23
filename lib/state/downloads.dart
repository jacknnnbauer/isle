import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../download/downloader.dart';
import 'settings.dart';
import 'storage.dart';

/// main() 里 override 成 BackgroundDownloader；默认（含测试）是什么都不做的空实现。
final downloaderProvider = Provider<Downloader>((ref) => const NoopDownloader());

class NoopDownloader implements Downloader {
  const NoopDownloader();
  @override
  Stream<DlUpdate> get updates => const Stream.empty();
  @override
  String pathFor(String filename) => filename;
  @override
  Future<void> enqueue(String url, DlMeta meta, {required bool wifiOnly}) async {}
  @override
  Future<void> cancel(String episodeId) async {}
  @override
  Future<void> deleteFile(String filename) async {}
}

@immutable
class DownloadRecord {
  const DownloadRecord({required this.meta, required this.status, this.progress, this.bytes, this.at});

  final DlMeta meta;
  final DlStatus status;
  final double? progress;
  final int? bytes;

  /// 下载完成的时间（自动下载按它保留最近几集）。
  final DateTime? at;

  bool get done => status == DlStatus.done;
  bool get inProgress => status == DlStatus.queued || status == DlStatus.running;

  DownloadRecord copyWith({DlStatus? status, double? progress, int? bytes, DateTime? at}) => DownloadRecord(
        meta: meta,
        status: status ?? this.status,
        progress: progress ?? this.progress,
        bytes: bytes ?? this.bytes,
        at: at ?? this.at,
      );

  Map<String, Object?> toJson() => {
        'meta': meta.encode(),
        'bytes': bytes,
        'at': at?.millisecondsSinceEpoch,
      };

  static DownloadRecord? fromJson(Map<String, dynamic> j) {
    final meta = DlMeta.decode(j['meta'] as String);
    if (meta == null) return null;
    return DownloadRecord(
      meta: meta,
      status: DlStatus.done,
      bytes: j['bytes'] as int?,
      at: j['at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
    );
  }
}

/// 每集的下载状态。完成的记录存在本地；进行中的由下载器在重启后恢复并继续上报。
class DownloadsNotifier extends Notifier<Map<String, DownloadRecord>> {
  /// 自动下载时每个节目最多保留几集。
  static const keepPerShow = 3;

  StreamSubscription<DlUpdate>? _sub;
  Downloader get _dl => ref.read(downloaderProvider);

  @override
  Map<String, DownloadRecord> build() {
    _sub = _dl.updates.listen(_onUpdate);
    ref.onDispose(() => _sub?.cancel());
    final raw = ref.read(prefsProvider).getString(StoreKeys.downloads);
    if (raw == null) return const {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          if (DownloadRecord.fromJson(e.value as Map<String, dynamic>) case final r?) e.key: r,
      };
    } on Object {
      return const {};
    }
  }

  /// 已下载单集的本地文件路径；没下载完为 null。
  String? localPath(String episodeId) {
    final r = state[episodeId];
    return (r != null && r.done) ? _dl.pathFor(r.meta.filename) : null;
  }

  /// 手动下载：不限 Wi‑Fi（用户自己点的）。自动下载只在 Wi‑Fi 下进行。
  Future<void> download(Episode e, {bool auto = false}) async {
    final url = e.audioUrl;
    final existing = state[e.id];
    if (url == null || (existing != null && (existing.done || existing.inProgress))) return;
    final meta = DlMeta(episodeId: e.id, showId: e.showId, filename: audioFilename(e.id, url), auto: auto);
    state = {...state, e.id: DownloadRecord(meta: meta, status: DlStatus.queued)};
    await _dl.enqueue(url, meta, wifiOnly: auto);
  }

  Future<void> cancel(String episodeId) async {
    await _dl.cancel(episodeId);
    _remove(episodeId);
  }

  Future<void> delete(String episodeId) async {
    final r = state[episodeId];
    if (r == null) return;
    await _dl.deleteFile(r.meta.filename);
    _remove(episodeId);
  }

  /// 刷新订阅时发现的新单集：开了「自动下载」就下载每个节目最新的一集（只在 Wi‑Fi 下）。
  void autoDownload(Iterable<Episode> newEpisodes) {
    if (!ref.read(settingsProvider).autoDownload) return;
    final newestPerShow = <String, Episode>{};
    for (final e in newEpisodes) {
      final cur = newestPerShow[e.showId];
      if (cur == null || (e.published ?? DateTime(0)).isAfter(cur.published ?? DateTime(0))) {
        newestPerShow[e.showId] = e;
      }
    }
    for (final e in newestPerShow.values) {
      download(e, auto: true);
    }
  }

  void _onUpdate(DlUpdate u) {
    final id = u.meta.episodeId;
    final cur = state[id] ?? DownloadRecord(meta: u.meta, status: u.status);
    switch (u.status) {
      case DlStatus.canceled:
        _remove(id);
        return;
      case DlStatus.done:
        state = {...state, id: cur.copyWith(status: DlStatus.done, progress: 1, bytes: u.bytes, at: DateTime.now())};
        _persist();
        if (u.meta.auto) _enforceRetention(u.meta.showId);
      case DlStatus.failed:
        state = {...state, id: cur.copyWith(status: DlStatus.failed)};
      case DlStatus.queued || DlStatus.running:
        state = {...state, id: cur.copyWith(status: u.status, progress: u.progress)};
    }
  }

  /// 每个节目的自动下载只保留最近 [keepPerShow] 集，多的删掉最早的。手动下载的不动。
  void _enforceRetention(String showId) {
    final auto = state.values.where((r) => r.done && r.meta.auto && r.meta.showId == showId).toList()
      ..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    for (final r in auto.skip(keepPerShow)) {
      delete(r.meta.episodeId);
    }
  }

  void _remove(String episodeId) {
    if (!state.containsKey(episodeId)) return;
    state = {...state}..remove(episodeId);
    _persist();
  }

  void _persist() {
    ref.read(prefsProvider).setString(
          StoreKeys.downloads,
          jsonEncode({
            for (final e in state.entries)
              if (e.value.done) e.key: e.value.toJson(),
          }),
        );
  }
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, Map<String, DownloadRecord>>(DownloadsNotifier.new);
