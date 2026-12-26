import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/io_client.dart';

import '../data/artwork.dart';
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
        try {
          f.deleteSync();
        } on FileSystemException {
          // 正在写入，删不掉就留着，写完会是好的。
        }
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

Future<String> _encodeInBackground(Feed feed) => Isolate.run(() => jsonEncode(feed.toJson()));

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
    ref.onDispose(() {
      _disposed = true;
      _flushTimer?.cancel();
    });
    return cached;
  }

  @override
  set state(Map<String, Feed> value) {
    registerRssShows(value.values.map((f) => f.show));
    super.state = value;
  }

  /// 抓取一个 RSS 并缓存（不自动订阅）。返回节目，供页面跳到详情。
  /// 启动时的刷新和点开节目可能同时要同一个，只下载一次。
  Future<Show> fetch(String feedUrl) async {
    final show = await _fetchOnce(feedUrl);
    _flush();
    return show;
  }

  Future<Show> _fetchOnce(String feedUrl) {
    final id = showIdFor(feedUrl);
    return _fetching[id] ??= _fetch(id, feedUrl).whenComplete(() {
      _fetching.remove(id); // 不能当返回值：它就是这个 Future，会变成自己等自己
    });
  }

  final _fetching = <String, Future<Show>>{};

  var _disposed = false;

  /// 正在成批读取（导入、启动刷新）。每换一次 [state]，几千集都要重新合并、排序一遍，
  /// 二三十个节目前后脚到就会一直卡，所以攒一小会儿一起放进去。
  var _bulk = 0;
  final _waiting = <String, Feed>{};
  final _toSubscribe = <String>[];
  Timer? _flushTimer;
  static const _flushEvery = Duration(milliseconds: 400);

  Feed? _of(String id) => _waiting[id] ?? state[id];

  /// [later]：不急着显示，也攒着。
  void _put(Feed feed, {bool later = false}) {
    if (_disposed) return;
    _waiting[feed.show.id] = feed;
    if (_bulk == 0 && !later) return _flush();
    _flushTimer ??= Timer(_flushEvery, _flush);
  }

  void _flush() {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_disposed) return;
    if (_waiting.isNotEmpty) {
      state = {...state, ..._waiting};
      _waiting.clear();
    }
    if (_toSubscribe.isNotEmpty) {
      ref.read(subscriptionsProvider.notifier).addAll(_toSubscribe);
      _toSubscribe.clear();
    }
  }

  /// 逐个处理 [urls]，同时最多 [workers] 个；一个慢的不耽误后面的。返回失败的个数。
  Future<int> _each(Iterable<String> urls, int workers, Future<void> Function(String url) run) async {
    var failures = 0;
    final pending = urls.iterator;
    Future<void> worker() async {
      while (pending.moveNext()) {
        final url = pending.current;
        try {
          await run(url);
        } on Object catch (e) {
          debugPrint('读取失败 $url：$e');
          failures++;
        }
      }
    }

    _bulk++;
    try {
      await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    } finally {
      _bulk--;
      _flush();
    }
    return failures;
  }

  /// 没有像样封面的订阅源，在后台找一张清楚的，找到就换上。
  Future<void> _findArtwork(Feed feed) async {
    final show = feed.show;
    if (show.artChecked || show.appleId != null || isAppleArtwork(show.imageUrl)) return;
    if (show.imageUrl == null && show.siteUrl == null) return;
    final found = await ref.read(remoteProvider).findArtwork(show);
    final now = _disposed ? null : _of(show.id);
    if (found == null || now == null || now.show.artChecked) return;
    final next = now.withShow(now.show.withArtwork(found.url));
    _put(next, later: true);
    await ref.read(feedCacheProvider).save(show.id, await _encodeInBackground(next));
  }

  Future<Show> _fetch(String id, String feedUrl) async {
    final cached = _of(id);
    final complete = cached != null && !cached.partial;
    try {
      final (:feed, :cacheJson) = await ref.read(remoteProvider).fetchFeed(
        feedUrl,
        preferImage: knownAppleArtwork(id),
        appleId: knownAppleId(id),
        knownIds: () {
          _parsing.add(id);
          return _knownIds(id);
        },
        cached: complete ? cached : null,
        // 几千集的节目：下载到一部分就先显示，不等整份下完、解析完。
        onEarly: complete
            ? null
            : (early) {
                if (_of(id)?.partial ?? true) _put(_withOlder(early));
              },
      );
      // 先显示再写盘。
      _put(feed);
      unawaited(_findArtwork(feed).catchError((Object e) => debugPrint('找封面失败 ${feed.show.title}：$e')));
      if (cacheJson != null) await ref.read(feedCacheProvider).save(feed.show.id, cacheJson);
      return feed.show;
    } finally {
      _parsing.remove(id);
    }
  }

  /// 已经显示的单集：音频地址 → id。
  Map<String, String> _knownIds(String id) => {
        for (final e in _of(id)?.episodes ?? const <Episode>[])
          if (e.audioUrl case final url?) url: e.id,
      };

  /// 新拿到的最近一批，接上已经显示着的更早的单集，不因为这次取得少就变短；同一集沿用原来的 id。
  Feed _withOlder(Feed feed) {
    final id = feed.show.id;
    final episodes = keepIds(feed.episodes, _knownIds(id));
    final ids = {for (final e in episodes) e.id};
    final older = [
      for (final e in _of(id)?.episodes ?? const <Episode>[])
        if (!ids.contains(e.id)) e,
    ];
    final all = [...episodes, ...older];
    if (older.isNotEmpty) {
      all.sort((a, b) => (b.published ?? noDate).compareTo(a.published ?? noDate));
    }
    return Feed(show: feed.show, episodes: all, fetchedAt: feed.fetchedAt, partial: true);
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
    bool settled() => _parsing.contains(show.id) || !(_of(show.id)?.partial ?? true);
    if (settled()) {
      _flush();
      return state.containsKey(show.id);
    }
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
    if (feed == null || settled()) {
      _flush();
      return state.containsKey(show.id);
    }
    feed = _withOlder(feed);
    _put(feed);
    _flush();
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
      // 订阅了但本机缓存没了（文件损坏被清掉）：按订阅记录里的地址重新取，节目不会从资料库里消失。
      for (final r in ref.read(subscriptionLogProvider).values)
        if (r.on && subs.contains(r.showId) && !state.containsKey(r.showId)) r.feedUrl,
    ];
    // 之前只有最近几集的节目，补齐后多出来的是旧单集，不算新出现。
    final partial = {
      for (final f in state.values)
        if (f.partial) f.show.id,
      for (final id in subs)
        if (!state.containsKey(id)) id,
    };
    final before = {
      for (final f in state.values)
        for (final e in f.episodes) e.id
    };
    // 同时最多 4 个：订阅多时一起下载会占满网络，这时点开节目就更慢。
    final failures = await _each(urls, 4, _fetchOnce);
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

  /// 导入 OPML：抓取并订阅，读到几个就先显示几个。onProgress(已完成, 总数)。返回 (成功, 失败)。
  Future<({int ok, int failed})> importOpml(String xml, {void Function(int done, int total)? onProgress}) async {
    final urls = [for (final e in parseOpml(xml)) e.feedUrl];
    var done = 0;
    onProgress?.call(0, urls.length);
    final failed = await _each(urls, 6, (url) async {
      try {
        _toSubscribe.add((await _fetchOnce(url)).id);
      } finally {
        onProgress?.call(++done, urls.length);
      }
    });
    return (ok: urls.length - failed, failed: failed);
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
const _fallbackAfter = Duration(milliseconds: 400);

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
    final known = show.id == id;
    if (known) unawaited(feeds.showRecent(show));
    // RSS 稍慢就同时向 Apple 目录要最近 200 集：有的服务器要等几秒才拒绝，那时列表已经在了。
    Future<bool>? more;
    final timer = Timer(_fallbackAfter, () {
      if (known && (ref.read(feedsProvider)[id]?.partial ?? true)) {
        more = feeds.showRecent(show, limit: _fallbackEpisodes);
      }
    });
    try {
      await feeds.fetch(feedUrl);
      state = {...state}..remove(id);
    } on Object catch (e) {
      debugPrint('读取失败 $feedUrl：$e');
      // 有的节目服务器只放行部分网络（如 feed.xyzfm.space）：退而求其次，用 Apple 目录里的最近 200 集。
      final cached = ref.read(feedsProvider)[id];
      timer.cancel();
      final fallback =
          known && (cached?.partial ?? true) && await (more ?? feeds.showRecent(show, limit: _fallbackEpisodes));
      state = {...state, id: fallback ? FeedLoad.recentOnly : FeedLoad.failed};
    } finally {
      timer.cancel();
    }
  }
}

final feedLoadProvider = NotifierProvider<FeedLoadNotifier, Map<String, FeedLoad>>(FeedLoadNotifier.new);

/// 所有节目：RSS 订阅源 + 示例节目（只在中文界面，见 [showSamplesProvider]）。
final showsProvider = Provider<List<Show>>((ref) {
  final feeds = ref.watch(feedsProvider);
  return [...feeds.values.map((f) => f.show), if (ref.watch(showSamplesProvider)) ...sampleShows];
});
