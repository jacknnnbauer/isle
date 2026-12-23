import 'dart:convert';
import 'dart:io';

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
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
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
    addTearDown(() => dir.delete(recursive: true));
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
}
