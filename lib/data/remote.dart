import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'rss.dart';
import 'site_icon.dart';

/// 网络请求失败（断网、超时、HTTP 错误）。
class NetworkException implements Exception {
  const NetworkException(this.message);
  final String message;
  @override
  String toString() => 'NetworkException: $message';
}

/// 搜索结果里的一个节目。
class SearchResult {
  const SearchResult({
    required this.title,
    required this.author,
    required this.feedUrl,
    this.imageUrl,
    this.category = '',
    this.episodeCount = 0,
    this.itunesId,
  });

  final String title;
  final String author;
  final String feedUrl;
  final String? imageUrl;
  final String category;
  final int episodeCount;

  /// Apple 播客的节目 id（collectionId），榜单和 lookup 用它对上号。
  final String? itunesId;

  SearchResult withImage(String? url) => SearchResult(
        title: title,
        author: author,
        feedUrl: feedUrl,
        imageUrl: url ?? imageUrl,
        category: category,
        episodeCount: episodeCount,
        itunesId: itunesId,
      );

  Map<String, Object?> toJson() => {
        'title': title,
        'author': author,
        'feedUrl': feedUrl,
        'imageUrl': imageUrl,
        'category': category,
        'episodeCount': episodeCount,
        'itunesId': itunesId,
      };

  factory SearchResult.fromJson(Map<String, dynamic> j) => SearchResult(
        title: j['title'] as String,
        author: j['author'] as String? ?? '',
        feedUrl: j['feedUrl'] as String,
        imageUrl: j['imageUrl'] as String?,
        category: j['category'] as String? ?? '',
        episodeCount: j['episodeCount'] as int? ?? 0,
        itunesId: j['itunesId'] as String?,
      );
}

/// 搜索到的单集（iTunes 单集搜索）。点开时读取所属节目的 RSS。
class EpisodeHit {
  const EpisodeHit({
    required this.title,
    required this.showTitle,
    required this.feedUrl,
    this.imageUrl,
    this.published,
    this.duration = Duration.zero,
  });

  final String title;
  final String showTitle;
  final String feedUrl;
  final String? imageUrl;
  final DateTime? published;
  final Duration duration;
}

/// 节目搜索。现在用 iTunes 搜索接口（免密钥）；换 Podcast Index 时再加一个实现。
abstract interface class PodcastSearch {
  /// [byAuthor] 只按主播 / 出品方名字搜。
  Future<List<SearchResult>> search(String term, {required bool english, bool byAuthor = false});

  Future<List<EpisodeHit>> searchEpisodes(String term, {required bool english});
}

/// 发现页的目录数据：Apple 播客榜单，以及按 id 批量查节目（补 RSS 地址和封面）。
abstract interface class PodcastCatalog {
  /// [genre] 为 Apple 播客分类 id（如科技 1318）；不传为总榜。
  Future<List<SearchResult>> topCharts({required bool english, int limit, int? genre});
  Future<List<SearchResult>> lookup(List<String> ids, {required bool english});
}

/// 抓取 RSS 与搜索共用的网络层。测试里换成 MockClient。
class Remote implements PodcastSearch, PodcastCatalog {
  Remote(this._client, {Duration timeout = const Duration(seconds: 20)}) : _timeout = timeout;
  final http.Client _client;

  /// 等响应头的时限，也是下载中两次收到数据之间允许的最长间隔。
  final Duration _timeout;
  static const _headers = {'User-Agent': 'Isle/0.4 (+https://github.com/jacknnnbauer/isle)'};

  /// 有的 RSS 套着好几层统计地址，默认只跟 5 次跳转不够。
  static http.Request _request(Uri uri) => http.Request('GET', uri)
    ..maxRedirects = 20
    ..headers.addAll(_headers);

  /// 抓取并解析一个 RSS，同时生成缓存用的 JSON。
  /// 大的 RSS 有好几 MB：解码、解析、编码都放在同一个后台 isolate 里，主线程只收结果。
  /// [preferImage]：已知的 Apple 封面（几十 KB），有的话代替 RSS 里常有几百 KB 的原图。
  /// [appleId]：已知的 Apple 节目 id，记在节目上。
  /// [knownIds] 在下载完、解析前才取：下载期间可能已经先显示了最近几集。
  /// [onEarly]：大的 RSS 下载到 [_earlyBytes] 时，先把已经收到的单集解析出来交给它，不等整份下完。
  /// [cached]：上次的完整结果；服务器说没变时直接返回它，[FetchedFeed.cacheJson] 为 null。
  Future<FetchedFeed> fetchFeed(
    String feedUrl, {
    String? preferImage,
    String? appleId,
    Map<String, String> Function()? knownIds,
    void Function(Feed early)? onEarly,
    Feed? cached,
  }) async {
    final art = cached != null && cached.show.artChecked ? (url: cached.show.imageUrl) : null;
    final url = feedUrl.trim();
    var finished = false;
    final (:bytes, :headers) = await _get(
      Uri.parse(url),
      headers: {
        if (cached?.etag case final tag?) 'If-None-Match': tag,
        if (cached?.lastModified case final date?) 'If-Modified-Since': date,
      },
      onHead: onEarly == null
          ? null
          : (head) => unawaited(_parseHeadInBackground(head, url, preferImage, appleId, knownIds?.call() ?? const {})
              .then((feed) => feed == null || finished ? null : onEarly(feed), onError: (_) {})),
    );
    if (bytes == null) return (feed: cached!.refreshedAt(DateTime.now()), cacheJson: null);
    final result = await _parseInBackground(
        bytes, url, preferImage, appleId, knownIds?.call() ?? const {}, art, headers['etag'], headers['last-modified']);
    finished = true;
    return result;
  }

  /// 从 Apple 目录取一批节目各自最近的 [limit] 集（一次请求，每个节目几 KB），按节目 id 返回。
  /// 完整的 RSS 常有几 MB，先用这个把列表显示出来。没有 [Show.appleId] 或目录里查不到的不在结果里。
  Future<Map<String, Feed>> recentEpisodes(List<Show> shows, {required bool english, int limit = 20}) async {
    final byApple = {
      for (final s in shows)
        if (s.appleId case final id?) id: s,
    };
    if (byApple.isEmpty) return const {};
    final uri = Uri.https('itunes.apple.com', '/lookup', {
      'id': byApple.keys.join(','),
      'entity': 'podcastEpisode',
      'limit': '$limit',
      'country': english ? 'US' : 'CN',
    });
    return _parseRecentInBackground(await _getBytes(uri), byApple);
  }

  /// 给不是从 Apple 目录来的订阅源核对封面：自己的图够清楚就用它，否则去它的网站找高清图标。
  /// 都没有时 url 为 null（显示占位封面）。网站没连上时返回 null，下次再找。
  Future<({String? url})?> findArtwork(Show show) async {
    final own = show.imageUrl;
    final ownSize = own == null ? null : await _measure(Uri.tryParse(own));
    if (isGoodCover(ownSize)) return (url: own);
    final site = Uri.tryParse(show.siteUrl ?? '');
    final icon = site == null || !site.isScheme('http') && !site.isScheme('https') || site.host.isEmpty
        ? (url: null)
        : await (_sites[site.host] ??= _siteIcon(Uri(scheme: 'https', host: site.host, path: '/')));
    if (icon?.url != null) return icon;
    if (isUsableIcon(ownSize)) return (url: own);
    if (icon == null) _sites.remove(site!.host);
    return icon;
  }

  /// 同一个网站的几个栏目只找一次。
  final _sites = <String, Future<({String? url})?>>{};

  static const _artTimeout = Duration(seconds: 12);

  Future<({String? url})?> _siteIcon(Uri home) async {
    var reached = false;
    var html = '';
    var page = home;
    try {
      final res = await _client.send(_request(home)).timeout(_artTimeout);
      reached = true;
      if (res case http.BaseResponseWithUrl(:final url)) page = url;
      html = utf8.decode(await _head(res, 384 * 1024), allowMalformed: true);
    } on Exception {
      // 首页打不开或不让程序读，图标的固定地址还可以试。
    }
    // 只量最可能的几张，大的在前，先够用的先用。
    for (final icon in siteIcons(html, page).take(4)) {
      final size = await _measure(icon);
      if (isUsableIcon(size)) return (url: '$icon');
    }
    return reached ? (url: null) : null;
  }

  /// 图片的真实宽高；读不到或不是图片为 null。
  Future<(int, int)?> _measure(Uri? uri) async {
    if (uri == null) return null;
    try {
      final res = await _client.send(_request(uri)).timeout(_artTimeout);
      return res.statusCode == 200 ? imageSize(await _head(res, 64 * 1024)) : (await _head(res, 0), null).$2;
    } on Exception {
      return null;
    }
  }

  /// 只读开头 [max] 字节就断开，不把整张图、整个网页下完。
  Future<Uint8List> _head(http.StreamedResponse res, int max) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res.stream.timeout(_artTimeout)) {
      bytes.add(chunk);
      if (bytes.length >= max) break;
    }
    return bytes.takeBytes();
  }

  @override
  Future<List<SearchResult>> search(String term, {required bool english, bool byAuthor = false}) async {
    final q = term.trim();
    if (q.isEmpty) return const [];
    final uri = Uri.https('itunes.apple.com', '/search', {
      'media': 'podcast',
      'entity': 'podcast',
      'limit': '30',
      'term': q,
      if (byAuthor) 'attribute': 'authorTerm',
      // 商店区域决定能搜到哪些节目：中文界面用中国区，英文界面用美区。
      'country': english ? 'US' : 'CN',
    });
    return parseItunesResults(utf8.decode(await _getBytes(uri), allowMalformed: true));
  }

  @override
  Future<List<EpisodeHit>> searchEpisodes(String term, {required bool english}) async {
    final q = term.trim();
    if (q.isEmpty) return const [];
    final uri = Uri.https('itunes.apple.com', '/search', {
      'media': 'podcast',
      'entity': 'podcastEpisode',
      'limit': '30',
      'term': q,
      'country': english ? 'US' : 'CN',
    });
    return parseItunesEpisodes(utf8.decode(await _getBytes(uri), allowMalformed: true));
  }

  /// 榜单接口只给 id、名字和小图，没有 RSS 地址，所以再用 lookup 批量补齐（一次请求）。
  /// 榜单先取旧版 iTunes RSS（总榜和分类榜都支持，一直稳定）；它失败时总榜再试新接口
  /// rss.applemarketingtools.com。新接口有两个域名互相重定向，其中 rss.marketingtools.apple.com
  /// 时常连不上（2026-10-07 用户手机上总榜整块加载失败），所以不直接用它。
  @override
  Future<List<SearchResult>> topCharts({required bool english, int limit = 10, int? genre}) async {
    final cc = english ? 'us' : 'cn';
    final legacy =
        Uri.https('itunes.apple.com', '/$cc/rss/toppodcasts/limit=$limit${genre == null ? '' : '/genre=$genre'}/json');
    List<String> ids;
    try {
      ids = parseGenreChartIds(utf8.decode(await _getBytes(legacy), allowMalformed: true));
      if (ids.isEmpty) throw const NetworkException('empty chart');
    } on Exception {
      if (genre != null) rethrow;
      final modern = Uri.https('rss.applemarketingtools.com', '/api/v2/$cc/podcasts/top/$limit/podcasts.json');
      ids = parseChartIds(utf8.decode(await _getBytes(modern), allowMalformed: true));
    }
    return lookup(ids, english: english);
  }

  /// 按 id 批量查节目，结果按传入的顺序排（接口返回的顺序不保证）；查不到或没有 RSS 的跳过。
  @override
  Future<List<SearchResult>> lookup(List<String> ids, {required bool english}) async {
    if (ids.isEmpty) return const [];
    final uri = Uri.https('itunes.apple.com', '/lookup', {
      'id': ids.join(','),
      'entity': 'podcast',
      'country': english ? 'US' : 'CN',
    });
    final found = {
      for (final r in parseItunesResults(utf8.decode(await _getBytes(uri), allowMalformed: true))) r.itunesId: r,
    };
    return [
      for (final id in ids)
        if (found[id] case final r?) r,
    ];
  }

  /// 两段超时：等响应头最多 [_timeout]；下载正文时只要还在收数据就继续，
  /// 连续 [_timeout] 没有新数据才算超时。几 MB 的 RSS 在慢网络上要下好一会儿，不能卡总时长。
  Future<List<int>> _getBytes(Uri uri) async => (await _get(uri)).bytes!;

  /// 解压后收到这么多就先解析一次：通常已经有几十上百集。
  static const _earlyBytes = 384 * 1024;

  /// [headers] 里带了版本标记、服务器回答没变（304）时 bytes 为 null。
  Future<({List<int>? bytes, Map<String, String> headers})> _get(
    Uri uri, {
    Map<String, String> headers = const {},
    void Function(Uint8List head)? onHead,
  }) async {
    try {
      final request = _request(uri)..headers.addAll(headers);
      final res = await _client.send(request).timeout(_timeout);
      if (res.statusCode == 304 && headers.isNotEmpty) {
        await res.stream.drain<void>();
        return (bytes: null, headers: res.headers);
      }
      if (res.statusCode != 200) {
        await res.stream.drain<void>();
        throw NetworkException('HTTP ${res.statusCode}');
      }
      final all = BytesBuilder(copy: false);
      var early = onHead;
      await for (final chunk in res.stream.timeout(_timeout)) {
        all.add(chunk);
        if (early != null && all.length >= _earlyBytes) {
          early(all.toBytes());
          early = null;
        }
      }
      return (bytes: all.takeBytes(), headers: res.headers);
    } on TimeoutException {
      throw const NetworkException('请求超时');
    } on NetworkException {
      rethrow;
    } on Exception catch (e) {
      throw NetworkException('网络不可用：$e');
    }
  }
}

/// 抓取结果：解析好的订阅源 + 写缓存用的 JSON（在后台已经编码好）。
/// 服务器说没有变化时 cacheJson 为 null，不用再写盘。
typedef FetchedFeed = ({Feed feed, String? cacheJson});

/// 顶层函数：闭包只捕获参数，不会把 Remote（含 http.Client）带进 isolate。
Future<FetchedFeed> _parseInBackground(List<int> bytes, String feedUrl, String? preferImage, String? appleId,
        Map<String, String> knownIds, ({String? url})? art, String? etag, String? lastModified) =>
    Isolate.run(() => _parse(bytes, feedUrl, preferImage, appleId, knownIds, art, etag, lastModified));

Future<Feed?> _parseHeadInBackground(
        Uint8List bytes, String feedUrl, String? preferImage, String? appleId, Map<String, String> knownIds) =>
    Isolate.run(() {
      final feed = parseFeedHead(utf8.decode(bytes, allowMalformed: true), feedUrl: feedUrl, knownIds: knownIds);
      return feed == null
          ? null
          : Feed(
              show: feed.show.withApple(image: preferImage, id: appleId),
              episodes: feed.episodes,
              fetchedAt: feed.fetchedAt,
              partial: true);
    });

Future<Map<String, Feed>> _parseRecentInBackground(List<int> bytes, Map<String, Show> byApple) =>
    Isolate.run(() => parseRecentEpisodes(utf8.decode(bytes, allowMalformed: true), byApple));

FetchedFeed _parse(List<int> bytes, String feedUrl, String? preferImage, String? appleId, Map<String, String> knownIds,
    ({String? url})? art, String? etag, String? lastModified) {
  // 很多 RSS 不在响应头里写 charset，http 包会按 latin1 解码导致中文乱码，所以统一按 UTF-8 解。
  final parsed = parseFeed(utf8.decode(bytes, allowMalformed: true), feedUrl: feedUrl, knownIds: knownIds);
  final show = art == null ? parsed.show : parsed.show.withArtwork(art.url);
  final feed = Feed(
    show: show.withApple(image: preferImage, id: appleId),
    episodes: parsed.episodes,
    fetchedAt: parsed.fetchedAt,
    etag: etag,
    lastModified: lastModified,
  );
  return (feed: feed, cacheJson: jsonEncode(feed.toJson()));
}

/// 解析 iTunes 搜索接口的 JSON；没有 RSS 地址的结果（付费 / 下架）跳过。
List<SearchResult> parseItunesResults(String json) {
  final results = (jsonDecode(json) as Map<String, dynamic>)['results'] as List? ?? const [];
  return [
    for (final r in results.cast<Map<String, dynamic>>())
      if (r['feedUrl'] case final String url when url.isNotEmpty)
        SearchResult(
          title: r['collectionName'] as String? ?? '',
          author: r['artistName'] as String? ?? '',
          feedUrl: url,
          imageUrl: (r['artworkUrl600'] ?? r['artworkUrl100']) as String?,
          category: r['primaryGenreName'] as String? ?? '',
          episodeCount: r['trackCount'] as int? ?? 0,
          itunesId: r['collectionId']?.toString(),
        ),
  ];
}

/// 解析 Apple 目录返回的单集，按节目 id 归好；[byApple] 是 Apple 节目 id → 节目。
Map<String, Feed> parseRecentEpisodes(String json, Map<String, Show> byApple, {DateTime? now}) {
  final results = (jsonDecode(json) as Map<String, dynamic>)['results'] as List? ?? const [];
  final episodes = <String, Map<String, Episode>>{};
  for (final r in results.cast<Map<String, dynamic>>()) {
    final show = byApple[r['collectionId']?.toString()];
    final url = r['episodeUrl'] as String?;
    if (show == null || r['kind'] != 'podcast-episode' || url == null || url.isEmpty) continue;
    final guid = (r['episodeGuid'] as String?)?.trim() ?? '';
    final id = episodeIdFor(show.id, guid.isEmpty ? url : guid);
    (episodes[show.id] ??= {})[id] = Episode(
      id: id,
      showId: show.id,
      number: '',
      title: r['trackName'] as String? ?? '',
      summary: plainText(r['description'] as String? ?? r['shortDescription'] as String? ?? ''),
      dateLabel: '',
      duration: Duration(milliseconds: (r['trackTimeMillis'] as num?)?.toInt() ?? 0),
      audioUrl: url,
      published: DateTime.tryParse(r['releaseDate'] as String? ?? '')?.toLocal(),
    );
  }
  return {
    for (final show in byApple.values)
      if (episodes[show.id] case final list?)
        show.id: Feed(
          show: show,
          episodes: list.values.toList()..sort((a, b) => (b.published ?? noDate).compareTo(a.published ?? noDate)),
          fetchedAt: now ?? DateTime.now(),
          partial: true,
        ),
  };
}

/// 解析旧版 iTunes 分类榜 JSON（feed.entry[].id.attributes.im:id）；只有一条时 entry 是对象而不是数组。
List<String> parseGenreChartIds(String json) {
  final feed = (jsonDecode(json) as Map<String, dynamic>)['feed'] as Map<String, dynamic>? ?? const {};
  final entry = feed['entry'];
  final entries = entry is List ? entry : (entry == null ? const [] : [entry]);
  return [
    for (final e in entries.cast<Map<String, dynamic>>())
      if (((e['id'] as Map?)?['attributes'] as Map?)?['im:id'] case final String id) id,
  ];
}

/// 解析 Apple 榜单 JSON，返回按名次排列的节目 id。
List<String> parseChartIds(String json) {
  final feed = (jsonDecode(json) as Map<String, dynamic>)['feed'] as Map<String, dynamic>? ?? const {};
  final results = feed['results'] as List? ?? const [];
  return [
    for (final r in results.cast<Map<String, dynamic>>())
      if (r['id'] case final String id) id,
  ];
}

/// 解析 iTunes 单集搜索的 JSON；没有 RSS 地址的跳过（点开要靠它读节目）。
List<EpisodeHit> parseItunesEpisodes(String json) {
  final results = (jsonDecode(json) as Map<String, dynamic>)['results'] as List? ?? const [];
  return [
    for (final r in results.cast<Map<String, dynamic>>())
      if (r['feedUrl'] case final String url when url.isNotEmpty)
        EpisodeHit(
          title: r['trackName'] as String? ?? '',
          showTitle: r['collectionName'] as String? ?? '',
          feedUrl: url,
          imageUrl: (r['artworkUrl600'] ?? r['artworkUrl160'] ?? r['artworkUrl60']) as String?,
          published: DateTime.tryParse(r['releaseDate'] as String? ?? ''),
          duration: Duration(milliseconds: (r['trackTimeMillis'] as num?)?.toInt() ?? 0),
        ),
  ];
}
