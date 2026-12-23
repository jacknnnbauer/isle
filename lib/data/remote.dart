import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'rss.dart';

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

  /// 抓取并解析一个 RSS，同时生成缓存用的 JSON。
  /// 大的 RSS 有好几 MB：解码、解析、编码都放在同一个后台 isolate 里，主线程只收结果。
  /// [preferImage]：已知的 Apple 封面（几十 KB），有的话代替 RSS 里常有几百 KB 的原图。
  Future<FetchedFeed> fetchFeed(String feedUrl, {String? preferImage}) async {
    final bytes = await _getBytes(Uri.parse(feedUrl.trim()));
    return _parseInBackground(bytes, feedUrl.trim(), preferImage);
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
  Future<List<int>> _getBytes(Uri uri) async {
    try {
      final res = await _client.send(http.Request('GET', uri)..headers.addAll(_headers)).timeout(_timeout);
      if (res.statusCode != 200) {
        await res.stream.drain<void>();
        throw NetworkException('HTTP ${res.statusCode}');
      }
      return await http.ByteStream(res.stream.timeout(_timeout)).toBytes();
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
typedef FetchedFeed = ({Feed feed, String cacheJson});

/// 顶层函数：闭包只捕获参数，不会把 Remote（含 http.Client）带进 isolate。
Future<FetchedFeed> _parseInBackground(List<int> bytes, String feedUrl, String? preferImage) =>
    Isolate.run(() => _parse(bytes, feedUrl, preferImage));

FetchedFeed _parse(List<int> bytes, String feedUrl, String? preferImage) {
  // 很多 RSS 不在响应头里写 charset，http 包会按 latin1 解码导致中文乱码，所以统一按 UTF-8 解。
  var feed = parseFeed(utf8.decode(bytes, allowMalformed: true), feedUrl: feedUrl);
  if (preferImage != null) {
    feed = Feed(show: feed.show.withImage(preferImage), episodes: feed.episodes, fetchedAt: feed.fetchedAt);
  }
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
