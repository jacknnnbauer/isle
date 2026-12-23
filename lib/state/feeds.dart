import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/io_client.dart';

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
  /// 同一个节目的写入排队：最近几集和完整列表可能前后脚写，不能交错。
  Future<void> save(String showId, String json) {
    final dir = _dir;
    if (dir == null) return Future.value();
    final previous = _writes[showId] ?? Future<void>.value();
    final file = File('${dir.path}${Platform.pathSeparator}$showId.json');
    final write = previous.then((_) => file.writeAsString(json));
    _writes[showId] = write.then((_) {}, onError: (_) {});
    return write;
  }

  final _writes = <String, Future<void>>{};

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
  // 连接多留一会儿（默认 15 秒）：看完首页再点节目时不用重新握手。
  final client = IOClient(HttpClient()..idleTimeout = const Duration(seconds: 60));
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
    final id = showIdFor(feedUrl);
    try {
      final (:feed, :cacheJson) = await ref.read(remoteProvider).fetchFeed(
        feedUrl,
        preferImage: knownAppleArtwork(id),
        appleId: knownAppleId(id),
        knownIds: () {
          _parsing.add(id);
          return {
            for (final e in state[id]?.episodes ?? const <Episode>[])
              if (e.audioUrl case final url?) url: e.id,
          };
        },
      );
      // 先显示再写盘。
      state = {...state, feed.show.id: feed};
      await ref.read(feedCacheProvider).save(feed.show.id, cacheJson);
      return feed.show;
    } finally {
      _parsing.remove(id);
    }
  }

  /// 完整 RSS 已经下载完、正在解析的节目：这时不再插入最近几集，免得 id 对不上。
  final _parsing = <String>{};

  /// 提前取好的最近几集，按节目 id。只放内存，点开节目时才进 [state]。
  final _recent = <String, Feed>{};
  final _prefetching = <String>{};

  bool get _english => ref.read(settingsProvider).locale.languageCode == 'en';

  /// 提前取首页上这些节目的最近几集（一次请求），点开时列表立刻就有。失败不提示，点开时会再取。
  Future<void> prefetch(Iterable<Show> shows) async {
    if (!prefetchRecentEpisodes) return;
    final want = <String, Show>{
      for (final s in shows)
        if (s.appleId != null && !state.containsKey(s.id) && !_recent.containsKey(s.id) && !_prefetching.contains(s.id))
          s.id: s,
    }.values.take(_prefetchMax).toList();
    if (want.isEmpty) return;
    final ids = {for (final s in want) s.id};
    _prefetching.addAll(ids);
    try {
      _recent.addAll(await ref.read(remoteProvider).recentEpisodes(want, english: _english, limit: _prefetchEpisodes));
    } on Object catch (e) {
      debugPrint('预取单集失败：$e');
    } finally {
      _prefetching.removeAll(ids);
    }
  }

  /// 先把这个节目最近的单集显示出来（预取过的直接用，没有就向 Apple 目录要）；已有完整列表时不动。
  /// 返回这个节目现在有没有单集可看。[limit] 不为空时不用预取的，重新取这么多集。
  Future<bool> showRecent(Show show, {int? limit}) async {
    bool settled() => _parsing.contains(show.id) || !(state[show.id]?.partial ?? true);
    if (settled()) return state.containsKey(show.id);
    var feed = limit == null ? _recent[show.id] : null;
    if (feed == null && show.appleId != null) {
      try {
        final found =
            await ref.read(remoteProvider).recentEpisodes([show], english: _english, limit: limit ?? _recentEpisodes);
        feed = found[show.id];
      } on Object catch (e) {
        debugPrint('读取最近单集失败 ${show.title}：$e');
      }
    }
    if (feed == null || settled()) return state.containsKey(show.id);
    // 上次留下的更早的单集接在后面，不因为这次取得少就变短。
    final ids = {for (final e in feed.episodes) e.id};
    final older = [
      for (final e in state[show.id]?.episodes ?? const <Episode>[])
        if (!ids.contains(e.id)) e,
    ];
    if (older.isNotEmpty) {
      final all = [...feed.episodes, ...older]
        ..sort((a, b) => (b.published ?? DateTime(0)).compareTo(a.published ?? DateTime(0)));
      feed = Feed(show: feed.show, episodes: all, fetchedAt: feed.fetchedAt, partial: true);
    }
    state = {...state, show.id: feed};
    // 也存盘：完整的 RSS 一直读不到时，订阅了的节目重启后还在。
    unawaited(ref
        .read(feedCacheProvider)
        .save(show.id, jsonEncode(feed.toJson()))
        .then((_) {}, onError: (Object e) => debugPrint('写缓存失败：$e')));
    return true;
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
    // 之前只有最近几集的节目，补齐后多出来的是旧单集，不算新出现。
    final partial = {
      for (final f in state.values)
        if (f.partial) f.show.id
    };
    final before = {
      for (final f in state.values)
        for (final e in f.episodes) e.id
    };
    // 同时最多 4 个：订阅多时一起下载会占满网络，这时点开节目就更慢。
    var failures = 0;
    final pending = urls.iterator;
    Future<void> worker() async {
      while (pending.moveNext()) {
        final u = pending.current;
        try {
          await fetch(u);
        } on Object catch (e) {
          debugPrint('刷新失败 $u：$e');
          failures++;
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    // 这次刷新新出现的单集（只看已订阅的节目）交给自动下载。
    final fresh = [
      for (final f in state.values)
        if (subs.contains(f.show.id) && !partial.contains(f.show.id))
          for (final e in f.episodes)
            if (!before.contains(e.id)) e,
    ];
    if (fresh.isNotEmpty) ref.read(downloadsProvider.notifier).autoDownload(fresh);
    return failures;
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

/// 首页节目的最近几集要不要提前取；自动测试里关掉。
bool prefetchRecentEpisodes = true;

/// 预取：一次最多多少个节目、每个几集（够填满节目页第一屏）。25 个节目约 100 多 KB。
const _prefetchMax = 25;
const _prefetchEpisodes = 6;

/// 没预取到、点开时现取的集数；完整 RSS 读不到时改取的集数（Apple 目录最多给 200）。
const _recentEpisodes = 20;
const _fallbackEpisodes = 200;

/// [recentOnly]：完整的 RSS 读不到，只有 Apple 目录给的最近一批。
enum FeedLoad { loading, failed, recentOnly }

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
    final feeds = ref.read(feedsProvider.notifier);
    final show = showById(id);
    // 完整的 RSS 和最近几集同时要，谁先到先显示谁。
    if (show.id == id) unawaited(feeds.showRecent(show));
    try {
      await feeds.fetch(feedUrl);
      state = {...state}..remove(id);
    } on Object catch (e) {
      debugPrint('读取失败 $feedUrl：$e');
      // 有的节目服务器只放行部分网络（如 feed.xyzfm.space）：退而求其次，用 Apple 目录里的最近 200 集。
      final cached = ref.read(feedsProvider)[id];
      final fallback =
          show.id == id && (cached?.partial ?? true) && await feeds.showRecent(show, limit: _fallbackEpisodes);
      state = {...state, id: fallback ? FeedLoad.recentOnly : FeedLoad.failed};
    }
  }
}

final feedLoadProvider = NotifierProvider<FeedLoadNotifier, Map<String, FeedLoad>>(FeedLoadNotifier.new);

/// 所有节目：RSS 订阅源 + 示例节目（只在中文界面，见 [showSamplesProvider]）。
final showsProvider = Provider<List<Show>>((ref) {
  final feeds = ref.watch(feedsProvider);
  return [...feeds.values.map((f) => f.show), if (ref.watch(showSamplesProvider)) ...sampleShows];
});
