import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/remote.dart';
import '../data/rss.dart';
import '../data/sample_data.dart';
import 'feeds.dart';
import 'settings.dart';
import 'storage.dart';

enum ChartsStatus { ready, loading, failed }

/// 首页「发现」的三块内容：为你推荐、编辑精选、热门榜单。
class Discover {
  const Discover({
    required this.recommended,
    required this.picks,
    required this.charts,
    this.chartsStatus = ChartsStatus.ready,
  });

  final List<Show> recommended;
  final List<Show> picks;
  final List<Show> charts;

  /// 榜单为空时说明原因：还在加载，或加载失败（显示重试）。
  final ChartsStatus chartsStatus;
}

final catalogProvider = Provider<PodcastCatalog>((ref) => ref.watch(remoteProvider));

/// 英文界面（美区）的编辑推荐。元数据写全：没网也能显示和打开，封面图联网后用 lookup 补上。
/// 换推荐时改这里（itunesId 要和 feedUrl 对得上，可用 itunes.apple.com/lookup?id= 核对）。
const curatedForYouEn = [
  SearchResult(
      itunesId: '201671138',
      title: 'This American Life',
      author: 'This American Life',
      category: 'Society & Culture',
      feedUrl: 'https://www.thisamericanlife.org/podcast/rss.xml'),
  SearchResult(
      itunesId: '290783428',
      title: 'Planet Money',
      author: 'NPR',
      category: 'Business',
      feedUrl: 'https://feeds.npr.org/510289/podcast.xml'),
  SearchResult(
      itunesId: '354668519',
      title: 'Freakonomics Radio',
      author: 'Freakonomics Radio + Stitcher',
      category: 'Documentary',
      feedUrl: 'https://feeds.simplecast.com/Y8lFbOT4'),
  SearchResult(
      itunesId: '1150510297',
      title: 'How I Built This with Guy Raz',
      author: 'Guy Raz | Wondery',
      category: 'Business',
      feedUrl: 'https://rss.art19.com/how-i-built-this'),
  SearchResult(
      itunesId: '523121474',
      title: 'TED Radio Hour',
      author: 'NPR',
      category: 'Technology',
      feedUrl: 'https://feeds.npr.org/510298/podcast.xml'),
  SearchResult(
      itunesId: '278981407',
      title: 'Stuff You Should Know',
      author: 'iHeartPodcasts',
      category: 'Society & Culture',
      feedUrl:
          'https://www.omnycontent.com/d/playlist/e73c998e-6e60-432f-8610-ae210140c5b1/a91018a4-ea4f-4130-bf55-ae270180c327/44710ecc-10bb-48d1-93c7-ae270180c33e/podcast.rss'),
];

/// 英文界面的编辑精选（文案见 ARB 的 pickTitle / pickBody）。
const curatedPicksEn = [
  SearchResult(
      itunesId: '394775318',
      title: '99% Invisible',
      author: 'Roman Mars',
      category: 'Design',
      feedUrl: 'https://feeds.simplecast.com/BqbsxVfO'),
  SearchResult(
      itunesId: '152249110',
      title: 'Radiolab',
      author: 'WNYC Studios',
      category: 'Natural Sciences',
      feedUrl: 'https://feeds.simplecast.com/EmVW7VGp'),
  SearchResult(
      itunesId: '1028908750',
      title: 'Hidden Brain',
      author: 'Hidden Brain, Shankar Vedantam',
      category: 'Social Sciences',
      feedUrl: 'https://feeds.simplecast.com/kwWc0lhf'),
];

/// 中文界面（中国区）的编辑推荐，2026-11-07 核对过 iTunes id 与 RSS 都能用（跳岛FM 的 RSS 返回 402，没选）。
const curatedForYouZh = [
  SearchResult(
      itunesId: '1493503146',
      title: '忽左忽右',
      author: 'JustPod',
      category: '社会与文化',
      feedUrl: 'https://feed.xyzfm.space/cv4bkgpuglwp'),
  SearchResult(
      itunesId: '1183662640',
      title: '声东击西',
      author: 'ETW Studio',
      category: '社会与文化',
      feedUrl: 'https://feeds.fireside.fm/shengdongjixi/rss'),
  SearchResult(
      itunesId: '1256399960',
      title: '故事FM',
      author: '寇爱哲',
      category: '社会与文化',
      feedUrl: 'https://feeds.storyfm.cn/storyfm.xml'),
  SearchResult(
      itunesId: '1559695855',
      title: '知行小酒馆',
      author: '有知有行',
      category: '商务',
      feedUrl: 'https://feed.xyzfm.space/j8yp8gxkmgqr'),
  SearchResult(
      itunesId: '1615939013',
      title: '半拿铁 | 商业沉浮录',
      author: '潇磊&刘飞',
      category: '创业',
      feedUrl: 'https://proxy.wavpub.com/caffebreve.xml'),
  SearchResult(
      itunesId: '1482731836',
      title: '文化有限',
      author: '文化有限',
      category: '图书',
      feedUrl: 'https://s1.proxy.wavpub.com/weknownothing.xml'),
];

/// 中文编辑精选「读懂城市的另一面」（文案见 ARB 的 pickTitle / pickBody）。
const curatedPicksZh = [
  SearchResult(
      itunesId: '1677723795',
      title: '城市有意思',
      author: 'Eunice Huang',
      category: '社会与文化',
      feedUrl: 'https://feed.xyzfm.space/gfugpb8ndjuq'),
  SearchResult(
      itunesId: '1533768416',
      title: '东腔西调',
      author: '大观天下志',
      category: '历史',
      feedUrl: 'https://www.ximalaya.com/album/41153937.xml'),
  SearchResult(
      itunesId: '676106704',
      title: '一席',
      author: '一席',
      category: '社会与文化',
      feedUrl: 'https://feed.xyzfm.space/jq7xytwpykrg'),
];

List<SearchResult> _forYou(bool english) => english ? curatedForYouEn : curatedForYouZh;
List<SearchResult> _picks(bool english) => english ? curatedPicksEn : curatedPicksZh;

/// 示例数据（只在自动测试里打开）下的中文首页：示例节目。
final _sample = Discover(
  recommended: [
    for (final id in const ['lib', 'edge', 'city', 'breath']) showById(id)
  ],
  picks: [
    for (final id in const ['city', 'edge', 'slow']) showById(id)
  ],
  charts: [
    for (final id in const ['bar', 'echo', 'joke', 'slow', 'breath', 'edge']) showById(id)
  ],
);

/// 发现页：推荐取引导页所选话题的热门节目（没选话题或还没取到时用编辑挑的），精选是编辑挑的真实节目，榜单取 Apple 播客实时榜（英文美区、中文中国区）。
/// 上次成功取到的榜单和封面按语言存在本机，下次打开先显示缓存、再在后台刷新；没网也不空着。
class DiscoverNotifier extends Notifier<Discover> {
  static const chartSize = 10;
  static const forYouSize = 12;
  bool _english = false;

  /// 选中的话题下标，从小到大。
  List<int> _topics = const [];

  /// 上次 build 时的话题；null = 还没 build 过。
  String? _topicKey;

  /// 切语言后，上一次还没回来的请求作废。
  int _generation = 0;

  @override
  Discover build() {
    _english = ref.watch(settingsProvider.select((s) => s.locale.languageCode == 'en'));
    // Set 按引用比较，拼成字符串再 select，话题真的变了才重建。
    final key = ref.watch(settingsProvider.select((s) => (s.topics.toList()..sort()).join(',')));
    _topics = [
      for (final t in key.split(','))
        if (int.tryParse(t) case final i? when i >= 0 && i < topicGenres.length) i,
    ];
    final topicsChanged = _topicKey != null && _topicKey != key;
    _topicKey = key;
    _generation++;
    if (!_english && showDemoContent) return _sample;
    final cache = _readCache();
    if (topicsChanged) {
      // 在「感兴趣的话题」里连点几个时，停手一秒再取，不每点一下就发一轮请求。
      final timer = Timer(const Duration(seconds: 1), () => refresh(force: false));
      ref.onDispose(timer.cancel);
    } else {
      scheduleMicrotask(() => refresh(force: false));
    }
    return _compose(
      cache.charts,
      cache.art,
      cache.forYou,
      cache.charts.isEmpty ? ChartsStatus.loading : ChartsStatus.ready,
    );
  }

  /// [force] 为 false 时（自动刷新），当天已经取过的话题推荐不再重取：每个话题要两次请求，Apple 接口限频。
  Future<void> refresh({bool force = true}) async {
    if (!_english && showDemoContent) return;
    final english = _english;
    final gen = _generation;
    final catalog = ref.read(catalogProvider);
    if (state.charts.isEmpty) state = _withStatus(ChartsStatus.loading);
    // 两个请求并行，各自失败互不影响：榜单挂了，推荐的封面照样能补上。
    // 发出时就各自接住错误（失败记为 null）：否则先失败的那个在等另一个的期间会变成未处理的异常。
    final chartsReq = catalog
        .topCharts(english: english, limit: chartSize)
        .then<List<SearchResult>?>((v) => v, onError: (Object _) => null);
    final artReq = catalog.lookup([
      for (final r in [..._forYou(english), ..._picks(english)]) r.itunesId!
    ], english: english).then<List<SearchResult>?>((v) => v, onError: (Object _) => null);
    final cache = _readCache();
    final forYouReq = !force && cache.forYouDay == _today ? null : _fetchForYou(catalog, english);
    // 榜单失败时保留缓存的旧榜单；封面失败时显示占位色块。
    final charts = await chartsReq ?? cache.charts;
    final fetchedArt = await artReq;
    final art = {
      ...cache.art,
      for (final r in fetchedArt ?? const <SearchResult>[])
        if (r.imageUrl case final url?) r.itunesId!: url,
    };
    if (gen != _generation) return;
    // 接口成功但一个节目都没有，也按失败处理（显示重试），不然会一直显示加载中。
    final status = charts.isNotEmpty ? ChartsStatus.ready : ChartsStatus.failed;
    _writeCache(charts, art, cache.forYou, cache.forYouDay);
    state = _compose(charts, art, cache.forYou, status);
    if (forYouReq == null) return;
    // 榜单先显示，不等话题；话题全部失败时保留上次的推荐。
    final fetched = await forYouReq;
    if (gen != _generation || fetched.shows.isEmpty) return;
    // 有话题没取到就不记日期，下次打开再补。
    _writeCache(charts, art, fetched.shows, fetched.complete ? _today : '');
    state = _compose(charts, art, fetched.shows, status);
  }

  static String get _today => DateTime.now().toIso8601String().substring(0, 10);

  /// 每个所选话题取热门，轮流各拿一档（第一名们在前），去掉重复的和编辑精选里已有的。
  Future<({List<SearchResult> shows, bool complete})> _fetchForYou(PodcastCatalog catalog, bool english) async {
    final lists = await Future.wait([
      for (final t in _topics)
        catalog
            .topCharts(english: english, genre: topicGenres[t], limit: forYouSize)
            .then<List<SearchResult>?>((v) => v, onError: (Object _) => null),
    ]);
    final seen = {for (final r in _picks(english)) r.itunesId};
    final shows = <SearchResult>[];
    for (var rank = 0; rank < forYouSize; rank++) {
      for (final list in lists) {
        if (list == null || rank >= list.length || shows.length >= forYouSize) continue;
        if (seen.add(list[rank].itunesId)) shows.add(list[rank]);
      }
    }
    return (shows: shows, complete: !lists.contains(null));
  }

  Discover _withStatus(ChartsStatus status) =>
      Discover(recommended: state.recommended, picks: state.picks, charts: state.charts, chartsStatus: status);

  Discover _compose(
      List<SearchResult> charts, Map<String, String> art, List<SearchResult> forYou, ChartsStatus status) {
    Show show(SearchResult r) => previewShow(
          feedUrl: r.feedUrl,
          appleId: r.itunesId,
          title: r.title,
          author: r.author,
          category: r.category,
          imageUrl: r.imageUrl ?? art[r.itunesId],
          episodeCount: r.episodeCount,
        );
    return Discover(
      recommended: [for (final r in forYou.isEmpty ? _forYou(_english) : forYou) show(r)],
      picks: [for (final r in _picks(_english)) show(r)],
      charts: [for (final r in charts) show(r)],
      chartsStatus: status,
    );
  }

  String get _cacheKey => _english ? StoreKeys.discoverEn : StoreKeys.discoverZh;

  static const _noCache = (
    charts: <SearchResult>[],
    art: <String, String>{},
    forYou: <SearchResult>[],
    forYouDay: '',
  );

  /// 话题推荐连同当时选的话题一起存，换了话题旧的就不算数。
  ({List<SearchResult> charts, Map<String, String> art, List<SearchResult> forYou, String forYouDay}) _readCache() {
    final raw = ref.read(prefsProvider).getString(_cacheKey);
    if (raw == null) return _noCache;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final same = _topics.isNotEmpty && j['topics'] == _topics.join(',');
      return (
        charts: [for (final x in (j['charts'] as List).cast<Map<String, dynamic>>()) SearchResult.fromJson(x)],
        art: (j['art'] as Map<String, dynamic>).cast<String, String>(),
        forYou: [
          if (same)
            for (final x in (j['forYou'] as List).cast<Map<String, dynamic>>()) SearchResult.fromJson(x),
        ],
        forYouDay: same ? j['forYouDay'] as String : '',
      );
    } on Object {
      return _noCache;
    }
  }

  void _writeCache(List<SearchResult> charts, Map<String, String> art, List<SearchResult> forYou, String forYouDay) {
    ref.read(prefsProvider).setString(
          _cacheKey,
          jsonEncode({
            'charts': [for (final r in charts) r.toJson()],
            'art': art,
            'topics': _topics.join(','),
            'forYou': [for (final r in forYou) r.toJson()],
            'forYouDay': forYouDay,
          }),
        );
  }
}

final discoverProvider = NotifierProvider<DiscoverNotifier, Discover>(DiscoverNotifier.new);

/// 话题（[SX.topics]，顺序一致）对应的 Apple 播客分类 id：科技、商业、人文、历史、健康、喜剧、旅行、心理。
/// 首页分类只用前 6 个；「为你推荐」按引导页选的话题取，8 个都用。
const topicGenres = [1318, 1321, 1324, 1487, 1512, 1303, 1320, 1517];

/// 首页分类筛选，参数是话题下标（0 = 科技）。取这个分类的 Apple 播客 Top 10（英文美区、中文中国区）；
/// 示例数据模式（自动测试）下中文从示例节目里按分类挑。
/// 结果在本次运行内缓存，来回切分类不重复请求；失败时页面上可重试（invalidate）。
final categoryShowsProvider = FutureProvider.family<List<Show>, int>((ref, topic) async {
  final english = ref.watch(settingsProvider.select((s) => s.locale.languageCode == 'en'));
  if (!english && showDemoContent) {
    final label = ref.watch(stringsProvider).topics[topic];
    return [
      for (final show in sampleShows)
        if (show.category.contains(label)) show,
    ];
  }
  final results = await ref.read(catalogProvider).topCharts(english: english, genre: topicGenres[topic]);
  final shows = [for (final r in results) showFromResult(r)];
  unawaited(ref.read(feedsProvider.notifier).prefetch(shows));
  return shows;
});

/// 搜索 / 榜单结果转成预览节目（id 与读取 RSS 后一致）。
Show showFromResult(SearchResult r) => previewShow(
      feedUrl: r.feedUrl,
      appleId: r.itunesId,
      title: r.title,
      author: r.author,
      category: r.category,
      imageUrl: r.imageUrl,
      episodeCount: r.episodeCount,
    );

/// 「完整榜单」页：Apple 播客 Top 50（英文美区、中文中国区）；示例数据模式下中文列出全部示例节目。
final fullChartsProvider = FutureProvider<List<Show>>((ref) async {
  final english = ref.watch(settingsProvider.select((s) => s.locale.languageCode == 'en'));
  if (!english && showDemoContent) return sampleShows;
  final results = await ref.read(catalogProvider).topCharts(english: english, limit: 50);
  final shows = [for (final r in results) showFromResult(r)];
  unawaited(ref.read(feedsProvider.notifier).prefetch(shows));
  return shows;
});
