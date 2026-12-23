import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/models.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/download/downloader.dart';
import 'package:podcast_app/state/downloads.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';

/// 记录下载请求；由测试决定什么时候「下载完成」。
class FakeDownloader implements Downloader {
  final _updates = StreamController<DlUpdate>.broadcast();
  final enqueued = <String, ({String url, DlMeta meta, bool wifiOnly})>{};
  final deleted = <String>[];
  final canceled = <String>[];

  @override
  Stream<DlUpdate> get updates => _updates.stream;
  @override
  String pathFor(String filename) => '/data/episodes/$filename';
  @override
  Future<void> enqueue(String url, DlMeta meta, {required bool wifiOnly}) async =>
      enqueued[meta.episodeId] = (url: url, meta: meta, wifiOnly: wifiOnly);
  @override
  Future<void> cancel(String episodeId) async => canceled.add(episodeId);
  @override
  Future<void> deleteFile(String filename) async => deleted.add(filename);

  Future<void> emit(String episodeId, DlStatus status, {double? progress, int? bytes}) async {
    _updates.add(DlUpdate(enqueued[episodeId]!.meta, status, progress: progress, bytes: bytes));
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> finish(String episodeId, {int bytes = 50 * 1024 * 1024}) => emit(episodeId, DlStatus.done, bytes: bytes);
}

class _RecordingAudio extends BaseAudioHandler {
  MediaItem? loaded;
  @override
  Future<void> playMediaItem(MediaItem item) async => loaded = item;
}

String _rss(int episodes) => '''<?xml version="1.0"?><rss version="2.0"><channel><title>甲节目</title>
${[
      for (var i = 1; i <= episodes; i++)
        '<item><title>第$i集</title><guid>g$i</guid><pubDate>Mon, 0$i Sep 2025 08:00:00 GMT</pubDate>'
            '<enclosure url="https://cdn.test/$i.m4a"/></item>',
    ].join()}</channel></rss>''';

void main() {
  late SharedPreferences prefs;
  late FakeDownloader dl;
  late _RecordingAudio audio;
  late Map<String, String> server;

  ProviderContainer launch() {
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      audioHandlerProvider.overrideWithValue(audio),
      downloaderProvider.overrideWithValue(dl),
      remoteProvider.overrideWithValue(Remote(MockClient((req) async {
        final body = server[req.url.toString()];
        return body == null ? http.Response('', 404) : http.Response.bytes(utf8.encode(body), 200);
      }))),
    ]);
    addTearDown(c.dispose);
    c.read(downloadsProvider); // 开始监听下载器
    return c;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dl = FakeDownloader();
    audio = _RecordingAudio();
    server = {'https://a.test/rss': _rss(2)};
  });

  final ep = sampleEpisodes.first; // E129，有音频地址

  test('下载：排队 → 进度 → 完成；列表里显示已下载和实际大小；重启后还在', () async {
    final c = launch();
    await c.read(downloadsProvider.notifier).download(ep);
    expect(c.read(downloadsProvider)[ep.id]!.status, DlStatus.queued);
    expect(dl.enqueued[ep.id]!.wifiOnly, isFalse, reason: '手动下载不限 Wi‑Fi');
    expect(dl.enqueued[ep.id]!.meta.filename, '${ep.id}.mp3');

    await dl.emit(ep.id, DlStatus.running, progress: 0.4);
    expect(c.read(downloadsProvider)[ep.id]!.progress, 0.4);

    await dl.finish(ep.id, bytes: 52 * 1024 * 1024);
    final merged = c.read(episodesProvider).firstWhere((e) => e.id == ep.id);
    expect(merged.downloaded, isTrue);
    expect(merged.sizeMb, 52);

    final again = launch();
    expect(again.read(downloadsProvider)[ep.id]!.done, isTrue);
  });

  test('已下载的单集播放本地文件', () async {
    final c = launch();
    await c.read(downloadsProvider.notifier).download(ep);
    await dl.finish(ep.id);
    c.read(playerProvider.notifier).play(c.read(episodesProvider).firstWhere((e) => e.id == ep.id));
    expect(audio.loaded!.id, Uri.file('/data/episodes/${ep.id}.mp3').toString());
  });

  test('取消下载、删除下载', () async {
    final c = launch();
    final dls = c.read(downloadsProvider.notifier);
    await dls.download(ep);
    await dls.cancel(ep.id);
    expect(dl.canceled, [ep.id]);
    expect(c.read(downloadsProvider), isEmpty);

    await dls.download(ep);
    await dl.finish(ep.id);
    await dls.delete(ep.id);
    expect(dl.deleted, ['${ep.id}.mp3']);
    expect(c.read(downloadsProvider), isEmpty);
    expect(launch().read(downloadsProvider), isEmpty, reason: '删除后重启也不应再出现');
  });

  test('下载失败后可以重新下载', () async {
    final c = launch();
    await c.read(downloadsProvider.notifier).download(ep);
    await dl.emit(ep.id, DlStatus.failed);
    expect(c.read(downloadsProvider)[ep.id]!.status, DlStatus.failed);
    dl.enqueued.clear();
    await c.read(downloadsProvider.notifier).download(ep);
    expect(dl.enqueued, contains(ep.id));
  });

  test('刷新发现新单集：自动下载每个节目最新的一集，只在 Wi‑Fi 下；首次订阅不触发', () async {
    final c = launch();
    final show = await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');
    expect(dl.enqueued, isEmpty, reason: '刚订阅时不自动下载已有单集');

    server['https://a.test/rss'] = _rss(4); // 新出了第 3、4 集
    await c.read(feedsProvider.notifier).refreshAll();
    expect(dl.enqueued.length, 1);
    final job = dl.enqueued.values.single;
    expect(job.wifiOnly, isTrue);
    expect(job.meta.auto, isTrue);
    expect(job.url, 'https://cdn.test/4.m4a', reason: '只下最新的一集');
    expect(job.meta.filename, endsWith('.m4a'));
    expect(job.meta.showId, show.id);
  });

  test('关掉自动下载就不下', () async {
    final c = launch();
    c.read(settingsProvider.notifier).setAutoDownload(false);
    await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');
    server['https://a.test/rss'] = _rss(4);
    await c.read(feedsProvider.notifier).refreshAll();
    expect(dl.enqueued, isEmpty);
  });

  test('自动下载每个节目只保留最近 3 集，手动下载的不受影响', () async {
    final c = launch();
    final dls = c.read(downloadsProvider.notifier);
    Episode fake(int i) => Episode(
          id: 'x-$i',
          showId: 'show-x',
          number: '',
          title: '$i',
          summary: '',
          dateLabel: '',
          duration: Duration.zero,
          audioUrl: 'https://cdn.test/x$i.mp3',
          published: DateTime(2025, 1, i),
        );
    await dls.download(fake(0)); // 手动下载
    await dl.finish('x-0');
    for (var i = 1; i <= 4; i++) {
      dls.autoDownload([fake(i)]);
      await Future<void>.delayed(Duration.zero);
      await dl.finish('x-$i');
      await Future<void>.delayed(const Duration(milliseconds: 2)); // 完成时间依次变晚
    }
    final kept = c.read(downloadsProvider).keys.toSet();
    expect(kept, {'x-0', 'x-2', 'x-3', 'x-4'});
    expect(dl.deleted, ['x-1.mp3']);
  });
}
