import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/models.dart';
import '../data/opml.dart';
import '../data/remote.dart';
import '../data/rss.dart';
import '../data/sample_data.dart';
import 'downloads.dart';
import 'library.dart';
import 'settings.dart';

/// 订阅源的本地缓存：每个节目一个 JSON 文件。启动时整体读入内存。
/// 节目多到需要跨节目查询单集时再换数据库（drift）。
class FeedCache {
  FeedCache(this._dir, [this._preloaded]);

  /// 测试用：不落盘。
  FeedCache.memory()
      : _dir = null,
        _preloaded = null;

  final Directory? _dir;

  /// [open] 在后台 isolate 里预先读好的缓存，第一次 [loadAll] 时交出。
  Map<String, Feed>? _preloaded;

  /// 大节目的缓存有几百 KB，解码放到后台 isolate，避免启动时卡住界面。
  static Future<FeedCache> open(Directory supportDir) async {
    final dir = Directory('${supportDir.path}${Platform.pathSeparator}feeds');
    await dir.create(recursive: true);
    return FeedCache(dir, await _readAllInBackground(dir.path));
  }

  /// 读出全部缓存；损坏的文件跳过并删除。
  Map<String, Feed> loadAll() {
    final pre = _preloaded;
    if (pre != null) {
      _preloaded = null;
      return pre;
    }
    final dir = _dir;
    if (dir == null) return {};
    return _readAll(dir);
  }

  static Map<String, Feed> _readAll(Directory dir) {
    final feeds = <String, Feed>{};
    for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      try {
        final feed = Feed.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
        feeds[feed.show.id] = feed;
      } on Object catch (e) {
        debugPrint('跳过损坏的订阅源缓存 ${f.path}：$e');
        f.deleteSync();
      }
    }
    return feeds;
  }

  /// 写入已编码好的 JSON（编码在抓取时的后台 isolate 里完成，这里只做异步写盘）。
  Future<void> save(String showId, String json) async {
    final dir = _dir;
    if (dir == null) return;
    await File('${dir.path}${Platform.pathSeparator}$showId.json').writeAsString(json);
  }

  /// 启动清理时用，和 [loadAll] 一样同步执行。
  void deleteSync(String showId) {
    final dir = _dir;
    if (dir == null) return;
    final f = File('${dir.path}${Platform.pathSeparator}$showId.json');
    if (f.existsSync()) f.deleteSync();
  }
}

Future<Map<String, Feed>> _readAllInBackground(String dirPath) =>
    Isolate.run(() => FeedCache._readAll(Directory(dirPath)));

/// main() 里 `FeedCache.open` 后 override；测试用 `FeedCache.memory()`。
final feedCacheProvider = Provider<FeedCache>((ref) => FeedCache.memory());

final remoteProvider = Provider<Remote>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return Remote(client);
});

final searchProvider = Provider<PodcastSearch>((ref) => ref.watch(remoteProvider));

/// 已抓取的 RSS 订阅源，按节目 id。包括已订阅的，和搜索后打开预览、还没订阅的。
class FeedsNotifier extends Notifier<Map<String, Feed>> {
  @override
  Map<String, Feed> build() {
    final cached = ref.read(feedCacheProvider).loadAll();
    // 预览过但没订阅的节目保留 7 天：再点开时直接用缓存，不用重新下载（以前启动就删，每次都要等）。
    final subs = ref.read(subscriptionsProvider);
    final expired = DateTime.now().subtract(previewCacheDays);
    for (final id
        in cached.keys.where((id) => !subs.contains(id) && cached[id]!.fetchedAt.isBefore(expired)).toList()) {
      cached.remove(id);
      ref.read(feedCacheProvider).deleteSync(id);
    }
    registerRssShows(cached.values.map((f) => f.show));
    return cached;
  }

  @override
  set state(Map<String, Feed> value) {
    registerRssShows(value.values.map((f) => f.show));
    super.state = value;
  }

  /// 抓取一个 RSS 并缓存（不自动订阅）。返回节目，供页面跳到详情。
  Future<Show> fetch(String feedUrl) async {
    final (:feed, :cacheJson) =
        await ref.read(remoteProvider).fetchFeed(feedUrl, preferImage: knownAppleArtwork(showIdFor(feedUrl)));
    await ref.read(feedCacheProvider).save(feed.show.id, cacheJson);
    state = {...state, feed.show.id: feed};
    return feed.show;
  }

  /// 抓取并订阅。已订阅的不会被取消。
  Future<Show> subscribe(String feedUrl) async {
    final show = await fetch(feedUrl);
    if (!ref.read(subscriptionsProvider).contains(show.id)) {
      ref.read(subscriptionsProvider.notifier).toggle(show.id);
    }
    return show;
  }

  /// 刷新所有已订阅的 RSS；返回失败的个数（断网时全部失败，保留旧缓存）。
  Future<int> refreshAll() async {
    final subs = ref.read(subscriptionsProvider);
    final urls = [
      for (final f in state.values)
        if (subs.contains(f.show.id) && f.show.feedUrl != null) f.show.feedUrl!,
    ];
    final before = {
      for (final f in state.values)
        for (final e in f.episodes) e.id
    };
    final results = await Future.wait(urls.map((u) async {
      try {
        await fetch(u);
        return true;
      } on Object catch (e) {
        debugPrint('刷新失败 $u：$e');
        return false;
      }
    }));
    // 这次刷新新出现的单集（只看已订阅的节目）交给自动下载。
    final fresh = [
      for (final f in state.values)
        if (subs.contains(f.show.id))
          for (final e in f.episodes)
            if (!before.contains(e.id)) e,
    ];
    if (fresh.isNotEmpty) ref.read(downloadsProvider.notifier).autoDownload(fresh);
    return results.where((ok) => !ok).length;
  }

  /// 导入 OPML：逐个抓取并订阅。onProgress(已完成, 总数)。返回 (成功, 失败)。
  Future<({int ok, int failed})> importOpml(String xml, {void Function(int done, int total)? onProgress}) async {
    final entries = parseOpml(xml);
    var ok = 0, failed = 0;
    // 并发 4 个，既不太慢也不至于把对方服务器打爆。
    for (var i = 0; i < entries.length; i += 4) {
      final batch = entries.skip(i).take(4);
      final results = await Future.wait(batch.map((e) async {
        try {
          await subscribe(e.feedUrl);
          return true;
        } on Object catch (err) {
          debugPrint('导入失败 ${e.feedUrl}：$err');
          return false;
        }
      }));
      ok += results.where((r) => r).length;
      failed += results.where((r) => !r).length;
      onProgress?.call(ok + failed, entries.length);
    }
    return (ok: ok, failed: failed);
  }

  /// 导出已订阅的 RSS 节目为 OPML；没有可导出的返回 null（示例节目没有 RSS 地址）。
  String? exportOpml() {
    final subs = ref.read(subscriptionsProvider);
    final entries = [
      for (final f in state.values)
        if (subs.contains(f.show.id) && f.show.feedUrl != null) (feedUrl: f.show.feedUrl!, title: f.show.title),
    ];
    return entries.isEmpty ? null : buildOpml(entries);
  }
}

final feedsProvider = NotifierProvider<FeedsNotifier, Map<String, Feed>>(FeedsNotifier.new);

/// 没订阅的节目缓存保留多久。
const previewCacheDays = Duration(days: 7);

/// 缓存超过这个时间，打开节目时在后台顺手刷新一次。
const feedStaleAfter = Duration(hours: 6);

enum FeedLoad { loading, failed }

/// 正在读取 / 读取失败的 RSS（按节目 id）。打开节目时不再盖一层「正在读取」挡住整页，
/// 而是先进节目页，单集列表的位置显示加载中或重试。
class FeedLoadNotifier extends Notifier<Map<String, FeedLoad>> {
  @override
  Map<String, FeedLoad> build() => const {};

  /// 读取（或刷新）一个 RSS。同一个正在读的不重复发请求；失败记下来给页面显示重试。
  Future<void> load(String feedUrl) async {
    final id = showIdFor(feedUrl);
    if (state[id] == FeedLoad.loading) return;
    state = {...state, id: FeedLoad.loading};
    try {
      await ref.read(feedsProvider.notifier).fetch(feedUrl);
      state = {...state}..remove(id);
    } on Object catch (e) {
      debugPrint('读取失败 $feedUrl：$e');
      state = {...state, id: FeedLoad.failed};
    }
  }
}

final feedLoadProvider = NotifierProvider<FeedLoadNotifier, Map<String, FeedLoad>>(FeedLoadNotifier.new);

/// 所有节目：RSS 订阅源 + 示例节目（只在中文界面，见 [showSamplesProvider]）。
final showsProvider = Provider<List<Show>>((ref) {
  final feeds = ref.watch(feedsProvider);
  return [...feeds.values.map((f) => f.show), if (ref.watch(showSamplesProvider)) ...sampleShows];
});
