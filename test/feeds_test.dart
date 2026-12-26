import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/models.dart';
import 'package:podcast_app/data/opml.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/rss.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/state/downloads.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';

String _rss(String title, {int episodes = 2}) => '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd"><channel>
<title>$title</title><itunes:author>作者</itunes:author>
${[
      for (var i = 1; i <= episodes; i++)
        '<item><title>$title 第$i集</title><guid>$title-$i</guid>'
            '<pubDate>Mon, 0$i Sep 2024 08:00:00 GMT</pubDate>'
            '<enclosure url="https://cdn.test/$title-$i.mp3" type="audio/mpeg"/></item>',
    ].join()}
</channel></rss>''';

/// 刚写完的文件可能还被系统（杀毒扫描）占着，删不掉就稍等再试。
Future<void> _remove(Directory dir) async {
  for (var i = 0;; i++) {
    try {
      await dir.delete(recursive: true);
      return;
    } on FileSystemException {
      if (i == 20) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  late SharedPreferences prefs;
  late Directory dir;

  /// 模拟服务器：路径 → RSS；不在表里的返回 404。可在测试中修改。
  late Map<String, String> server;

  ProviderContainer launch() {
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      feedCacheProvider.overrideWithValue(FeedCache(dir)),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      remoteProvider.overrideWithValue(Remote(MockClient((req) async {
        final body = server[req.url.toString()];
        // 用字节返回，并且不带 charset，模拟很多真实 RSS 的情况。
        return body == null
            ? http.Response('not found', 404)
            : http.Response.bytes(utf8.encode(body), 200, headers: {'content-type': 'application/rss+xml'});
      }))),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('feeds_test');
    addTearDown(() => _remove(dir));
    server = {'https://a.test/rss': _rss('甲节目'), 'https://b.test/rss': _rss('乙节目', episodes: 3)};
  });

  test('读取 RSS 后：已知 Apple 封面（几十 KB）时继续用它，不换成 RSS 里的大图；不知道时用 RSS 的', () async {
    server['https://img.test/rss'] = _rss('丁节目')
        .replaceFirst('<itunes:author>', '<itunes:image href="https://cdn.test/huge-cover.jpg"/><itunes:author>');
    const apple = 'https://is1-ssl.mzstatic.com/image/thumb/Podcasts1/v4/a/b/c/x.png/600x600bb.jpg';
    final c = launch();

    // 没有已知封面：用 RSS 的。
    final plain = await c.read(feedsProvider.notifier).fetch('https://img.test/rss');
    expect(plain.imageUrl, 'https://cdn.test/huge-cover.jpg');

    // 从榜单 / 推荐点开过（带 Apple 封面）：读完 RSS 仍用 Apple 封面，重新读取也不变。
    final id = showIdFor('https://b.test/rss');
    registerPreviewShow(previewShow(feedUrl: 'https://b.test/rss', title: '乙节目', imageUrl: apple));
    server['https://b.test/rss'] = server['https://b.test/rss']!
        .replaceFirst('<itunes:author>', '<itunes:image href="https://cdn.test/huge-b.jpg"/><itunes:author>');
    expect((await c.read(feedsProvider.notifier).fetch('https://b.test/rss')).imageUrl, apple);
    expect((await c.read(feedsProvider.notifier).fetch('https://b.test/rss')).imageUrl, apple);
    expect(c.read(feedsProvider)[id]!.show.imageUrl, apple);
  });

  test('中文界面订 2 个、英文界面再订 3 个：两种语言、重启后都是 5 个；缓存丢了刷新时按记录找回', () async {
    final urls = [for (var i = 1; i <= 5; i++) 'https://lang.test/$i'];
    for (final u in urls) {
      server[u] = _rss('节目 $u');
    }
    Set<String> library(ProviderContainer c) {
      final subs = c.read(subscriptionsProvider);
      return {
        for (final s in c.read(showsProvider))
          if (s.feedUrl != null && subs.contains(s.id)) s.feedUrl!,
      };
    }

    final c = launch();
    final settings = c.read(settingsProvider.notifier);
    for (final (i, u) in urls.indexed) {
      settings.setLocale(Locale(i < 2 ? 'zh' : 'en'));
      await c.read(feedsProvider.notifier).subscribe(u);
    }
    for (final lang in ['zh', 'en', 'zh']) {
      settings.setLocale(Locale(lang));
      expect(library(c), urls.toSet(), reason: lang);
    }
    expect(library(launch()), urls.toSet());

    dir.listSync().whereType<File>().first.deleteSync();
    final again = launch();
    expect(library(again), hasLength(4));
    await again.read(feedsProvider.notifier).refreshAll();
    expect(library(again), urls.toSet());
  });

  test('订阅一个 RSS：节目、单集出现在列表里，中文不乱码', () async {
    final c = launch();
    final show = await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');

    expect(show.title, '甲节目');
    expect(c.read(subscriptionsProvider), contains(show.id));
    expect(c.read(showsProvider).first.id, show.id);
    expect(showById(show.id).title, '甲节目');
    final eps = c.read(episodesProvider).ofShow(show.id);
    expect(eps.map((e) => e.title), ['甲节目 第2集', '甲节目 第1集']);
    expect(eps.first.dateLabel, '2024年9月2日'); // 不是今年，带年份
  });

  test('重启后从本地缓存读出，不需要联网', () async {
    final first = launch();
    final show = await first.read(feedsProvider.notifier).subscribe('https://a.test/rss');
    server.clear(); // 断网

    final second = launch();
    expect(second.read(feedsProvider).keys, [show.id]);
    expect(second.read(episodesProvider).ofShow(show.id), hasLength(2));
  });

  test('正式启动路径：缓存在后台 isolate 里读出', () async {
    final first = launch();
    // launch() 的缓存目录就是 dir；open() 读的是 <supportDir>/feeds，所以把 dir 当作 feeds 目录的上一级来用。
    final cache = await FeedCache.open(dir);
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      feedCacheProvider.overrideWithValue(cache),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      remoteProvider.overrideWithValue(first.read(remoteProvider)),
    ]);
    addTearDown(c.dispose);
    final show = await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');

    final reopened = await FeedCache.open(dir);
    expect(reopened.loadAll().keys, [show.id]);
  });

  test('预览过但没订阅的节目：7 天内重启后还在（再打开不用重新下载），超过 7 天清掉', () async {
    final first = launch();
    final preview = await first.read(feedsProvider.notifier).fetch('https://b.test/rss');
    expect(first.read(feedsProvider).keys, contains(preview.id));
    expect(launch().read(feedsProvider).keys, contains(preview.id));

    // 把缓存的读取时间改到 8 天前，模拟很久没打开。
    final feed = first.read(feedsProvider)[preview.id]!;
    final old =
        Feed(show: feed.show, episodes: feed.episodes, fetchedAt: DateTime.now().subtract(const Duration(days: 8)));
    await first.read(feedCacheProvider).save(preview.id, jsonEncode(old.toJson()));
    expect(launch().read(feedsProvider).keys, isNot(contains(preview.id)));
  });

  test('后台读取：读取中 / 失败可重试 / 成功后清除状态，同一个 RSS 不重复请求', () async {
    final c = launch();
    final load = c.read(feedLoadProvider.notifier);
    final id = showIdFor('https://a.test/rss');

    final first = load.load('https://a.test/rss');
    expect(c.read(feedLoadProvider)[id], FeedLoad.loading);
    await load.load('https://a.test/rss'); // 正在读，直接返回
    await first;
    expect(c.read(feedLoadProvider)[id], isNull);
    expect(c.read(episodesProvider).ofShow(id), hasLength(2));

    final missing = showIdFor('https://gone.test/rss');
    await load.load('https://gone.test/rss');
    expect(c.read(feedLoadProvider)[missing], FeedLoad.failed);
    server['https://gone.test/rss'] = _rss('丙节目');
    await load.load('https://gone.test/rss');
    expect(c.read(feedLoadProvider)[missing], isNull);
  });

  test('刷新：拿到新单集；失败的保留旧缓存并计数', () async {
    final c = launch();
    final a = await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');
    await c.read(feedsProvider.notifier).subscribe('https://b.test/rss');
    server['https://a.test/rss'] = _rss('甲节目', episodes: 4);
    server.remove('https://b.test/rss');

    final failed = await c.read(feedsProvider.notifier).refreshAll();
    expect(failed, 1);
    expect(c.read(episodesProvider).ofShow(a.id), hasLength(4));
    expect(c.read(episodesProvider).where((e) => e.title.startsWith('乙节目')), hasLength(3));
  });

  test('导入 OPML：成功的订阅，失败的计数', () async {
    final c = launch();
    final opml = buildOpml([
      (feedUrl: 'https://a.test/rss', title: '甲'),
      (feedUrl: 'https://b.test/rss', title: '乙'),
      (feedUrl: 'https://gone.test/rss', title: '已下线'),
    ]);
    final progress = <int>[];
    final r = await c.read(feedsProvider.notifier).importOpml(opml, onProgress: (done, _) => progress.add(done));

    expect((r.ok, r.failed), (2, 1));
    expect(progress.last, 3);
    expect(
        c.read(subscriptionsProvider), containsAll([showIdFor('https://a.test/rss'), showIdFor('https://b.test/rss')]));
  });

  test('导入 30 个：列表只更新几次（每次都要重算几千集），全部订上，重启后还在', () async {
    final c = launch();
    final urls = [for (var i = 0; i < 30; i++) 'https://many.test/$i'];
    for (final u in urls) {
      server[u] = _rss('节目 $u');
    }
    var updates = 0;
    c.listen(feedsProvider, (_, __) => updates++);
    final r = await c
        .read(feedsProvider.notifier)
        .importOpml(buildOpml([for (final u in urls) (feedUrl: u, title: u)]), onProgress: (_, __) {});
    expect((r.ok, r.failed), (30, 0));
    expect(updates, lessThan(15));
    expect(c.read(feedsProvider), hasLength(30));
    final ids = urls.map(showIdFor);
    expect(c.read(subscriptionsProvider), containsAll(ids));
    expect(launch().read(subscriptionsProvider), containsAll(ids));
    expect(c.read(subscriptionLogProvider), hasLength(30));
  });

  test('导出 OPML：只含已订阅的 RSS 节目，示例节目不导出', () async {
    final c = launch();
    expect(c.read(feedsProvider.notifier).exportOpml(), isNull);

    await c.read(feedsProvider.notifier).subscribe('https://a.test/rss');
    await c.read(feedsProvider.notifier).fetch('https://b.test/rss'); // 只预览
    final entries = parseOpml(c.read(feedsProvider.notifier).exportOpml()!);
    expect(entries, [(feedUrl: 'https://a.test/rss', title: '甲节目')]);
  });

  test('网络错误与格式错误分别报出', () async {
    final c = launch();
    server['https://html.test/'] = '<html><body>不是 RSS</body></html>';
    expect(c.read(feedsProvider.notifier).subscribe('https://none.test/rss'), throwsA(isA<NetworkException>()));
    expect(c.read(feedsProvider.notifier).subscribe('https://html.test/'), throwsA(isA<FeedFormatException>()));
  });

  test('大的 RSS：下载到一半就先显示已收到的单集；没变时刷新不重新下载', () async {
    const feed = 'https://big.test/rss';
    final id = showIdFor(feed);
    final notes = '简介' * 400;
    final items = [
      for (var i = 0; i < 400; i++)
        '<item><title>第$i集</title><guid>g$i</guid><description>$notes</description>'
            '<pubDate>${(DateTime.utc(2024, 9, 30).subtract(Duration(days: i)).day).toString().padLeft(2, '0')} '
            '${const [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec'
        ][DateTime.utc(2024, 9, 30).subtract(Duration(days: i)).month - 1]} '
            '${DateTime.utc(2024, 9, 30).subtract(Duration(days: i)).year} 08:00:00 GMT</pubDate>'
            '<enclosure url="https://cdn.test/$i.mp3"/></item>',
    ];
    final bytes = utf8.encode('<rss><channel><title>大节目</title>${items.join()}</channel></rss>');
    final gate = Completer<void>();
    var full = 0, unchanged = 0;
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      feedCacheProvider.overrideWithValue(FeedCache(dir)),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      remoteProvider.overrideWithValue(Remote(MockClient.streaming((req, _) async {
        if (req.headers['If-None-Match'] == '"v1"') {
          unchanged++;
          return http.StreamedResponse(const Stream.empty(), 304);
        }
        full++;
        return http.StreamedResponse(() async* {
          yield bytes.sublist(0, 500 * 1024);
          await gate.future;
          yield bytes.sublist(500 * 1024);
        }(), 200, headers: {'etag': '"v1"'});
      }))),
    ]);
    addTearDown(c.dispose);
    final notifier = c.read(feedsProvider.notifier);
    final loading = Future.wait([notifier.fetch(feed), notifier.fetch(feed)]); // 同时要两次，只下载一次
    for (var i = 0; i < 200 && !c.read(feedsProvider).containsKey(id); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final early = c.read(feedsProvider)[id]!;
    expect(early.partial, isTrue);
    expect(early.episodes.length, inInclusiveRange(50, 399));
    gate.complete();
    await loading;
    expect(full, 1);
    final done = c.read(feedsProvider)[id]!;
    expect(done.partial, isFalse);
    expect(done.episodes, hasLength(400));
    expect(done.episodes.take(early.episodes.length).map((e) => e.id), early.episodes.map((e) => e.id));

    await notifier.fetch(feed);
    expect((full, unchanged), (1, 1));
    expect(c.read(feedsProvider)[id]!.episodes, hasLength(400));
    expect(c.read(feedsProvider)[id]!.fetchedAt.isBefore(done.fetchedAt), isFalse);
    // 版本标记跟着缓存存盘，重启后还能用。
    expect(FeedCache(dir).loadAll()[id]!.etag, '"v1"');
  });

  /// Apple 目录的回答：每个 (guid, 音频地址, 标题) 一集，越靠前越新。
  String appleEpisodes(List<(String, String, String)> eps) => jsonEncode({
        'results': [
          {'kind': 'podcast', 'collectionId': 77, 'feedUrl': 'https://a.test/rss'},
          for (final (i, (guid, url, title)) in eps.indexed)
            {
              'kind': 'podcast-episode',
              'collectionId': 77,
              'episodeGuid': guid,
              'episodeUrl': url,
              'trackName': title,
              'trackTimeMillis': 60000,
              'releaseDate': '2024-09-0${9 - i}T08:00:00Z',
            },
        ],
      });

  group('先显示最近几集', () {
    const feed = 'https://a.test/rss';
    final id = showIdFor(feed);
    late Completer<void> rssGate;
    late int appleCalls;
    late String? rss;
    late String? apple;

    ProviderContainer start() {
      registerPreviewShow(previewShow(feedUrl: feed, title: '甲节目', appleId: '77', episodeCount: 5));
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        feedCacheProvider.overrideWithValue(FeedCache(dir)),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        remoteProvider.overrideWithValue(Remote(MockClient((req) async {
          String? body;
          if (req.url.host == 'itunes.apple.com') {
            appleCalls++;
            body = apple;
          } else {
            await rssGate.future;
            body = rss;
          }
          return body == null ? http.Response('', 403) : http.Response.bytes(utf8.encode(body), 200);
        }))),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 200 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(ok(), isTrue);
    }

    setUp(() {
      rssGate = Completer<void>();
      appleCalls = 0;
      rss = _rss('甲节目', episodes: 5);
      // 第二集的 guid 和 RSS 里的不同，音频地址相同。
      apple = appleEpisodes([
        ('甲节目-5', 'https://cdn.test/甲节目-5.mp3', '甲节目 第5集'),
        ('other-guid', 'https://cdn.test/甲节目-4.mp3', '甲节目 第4集'),
      ]);
    });
    tearDown(() => prefetchRecentEpisodes = false);

    test('RSS 还没回来就有单集；读完换成完整列表，已显示的单集 id 不变、进度还在', () async {
      final c = start();
      final loading = c.read(feedLoadProvider.notifier).load(feed);
      await until(() => c.read(feedsProvider).containsKey(id));
      expect(c.read(feedsProvider)[id]!.partial, isTrue);
      final early = c.read(episodesProvider).ofShow(id);
      expect(early.map((e) => e.title), ['甲节目 第5集', '甲节目 第4集']);
      expect(c.read(feedLoadProvider)[id], FeedLoad.loading);
      c.read(progressProvider.notifier).save(early[1].id, const Duration(seconds: 30));

      rssGate.complete();
      await loading;
      final full = c.read(episodesProvider).ofShow(id);
      expect(c.read(feedsProvider)[id]!.partial, isFalse);
      expect(full, hasLength(5));
      expect(full.take(2).map((e) => e.id), early.map((e) => e.id));
      expect(full[1].listened, const Duration(seconds: 30));
      expect(c.read(feedLoadProvider)[id], isNull);
      // 存盘的是完整列表，重启后 id 也不变。
      final again = start();
      expect(again.read(feedsProvider)[id]!.partial, isFalse);
      expect(again.read(episodesProvider).ofShow(id).map((e) => e.id), full.map((e) => e.id));
      // 再刷新一次，id 仍然不变。
      await again.read(feedsProvider.notifier).fetch(feed);
      expect(again.read(episodesProvider).ofShow(id).map((e) => e.id), full.map((e) => e.id));
    });

    test('预取过的节目：点开的同一刻就有单集，不用再问 Apple；重复预取不重复请求', () async {
      prefetchRecentEpisodes = true;
      final c = start();
      final shows = [showById(id)];
      await Future.wait([
        c.read(feedsProvider.notifier).prefetch(shows),
        c.read(feedsProvider.notifier).prefetch(shows),
      ]);
      await c.read(feedsProvider.notifier).prefetch(shows);
      expect(appleCalls, 1);
      expect(c.read(feedsProvider), isEmpty, reason: '只是预取，不进资料库和搜索');

      final loading = c.read(feedLoadProvider.notifier).load(feed);
      expect(c.read(episodesProvider).ofShow(id), hasLength(2));
      expect(appleCalls, 1);
      rssGate.complete();
      await loading;
      expect(c.read(episodesProvider).ofShow(id), hasLength(5));
    });

    test('RSS 被服务器拒绝：保留 Apple 给的最近单集，不算失败；两边都不行才算失败', () async {
      rss = null;
      rssGate.complete();
      final c = start();
      await c.read(feedLoadProvider.notifier).load(feed);
      expect(c.read(feedLoadProvider)[id], FeedLoad.recentOnly);
      expect(c.read(episodesProvider).ofShow(id), hasLength(2));

      // 排在还没写完的缓存后面写一份坏的：下次启动会丢掉它，等于没有缓存。
      await c.read(feedCacheProvider).save(id, '坏的');
      apple = null;
      final offline = start();
      await offline.read(feedLoadProvider.notifier).load(feed);
      expect(offline.read(feedLoadProvider)[id], FeedLoad.failed);
    });

    test('只有最近几集时就订阅了：之后补齐的旧单集不当成新单集自动下载', () async {
      final c = start();
      expect(await c.read(feedsProvider.notifier).showRecent(showById(id)), isTrue);
      c.read(subscriptionsProvider.notifier).toggle(id);
      rssGate.complete();
      expect(await c.read(feedsProvider.notifier).refreshAll(), 0);
      expect(c.read(episodesProvider).ofShow(id), hasLength(5));
      expect(c.read(downloadsProvider), isEmpty);
    });
  });
}
