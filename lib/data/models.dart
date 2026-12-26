import 'package:flutter/painting.dart';

/// 没有日期的排在最后。写成常量是因为在 Windows 上每造一个本地时间要几十微秒，排序几千集时会卡住界面。
final noDate = DateTime.utc(0);

class Show {
  const Show({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.schedule,
    required this.description,
    required this.coverBg,
    required this.coverFg,
    this.circleAt = const Alignment(0.8, -0.8),
    this.episodeCount = 0,
    this.feedUrl,
    this.imageUrl,
    this.appleId,
    this.siteUrl,
    this.artChecked = false,
  });

  final String id;
  final String title;
  final String author;
  final String category;
  final String schedule;
  final String description;

  /// 占位封面配色：没有封面图或图片加载前显示。
  final Color coverBg;
  final Color coverFg;
  final Alignment circleAt;

  /// 节目总集数（来自 RSS；示例数据只放了其中几集）。
  final int episodeCount;

  /// RSS 地址；示例节目为 null（不能刷新，也不会导出到 OPML）。
  final String? feedUrl;

  /// 封面图地址（itunes:image）。
  final String? imageUrl;

  /// Apple 播客的节目 id，用来快速取最近几集；不是从 Apple 目录来的为 null。
  final String? appleId;

  /// 节目（或网站）的首页，没有像样的封面时从这里找图标。
  final String? siteUrl;

  /// 封面已经核对过：[imageUrl] 是够清楚的图；为 null 就是找不到，用占位封面。
  final bool artChecked;

  /// 读完 RSS 后保留 Apple 目录里已知的信息：更小的封面、节目 id。为 null 的保持原样。
  Show withApple({String? image, String? id}) =>
      _copy(imageUrl: image ?? imageUrl, appleId: id ?? appleId, artChecked: artChecked);

  /// 核对过的封面。
  Show withArtwork(String? url) => _copy(imageUrl: url, appleId: appleId, artChecked: true);

  Show _copy({required String? imageUrl, required String? appleId, required bool artChecked}) => Show(
        id: id,
        title: title,
        author: author,
        category: category,
        schedule: schedule,
        description: description,
        coverBg: coverBg,
        coverFg: coverFg,
        circleAt: circleAt,
        episodeCount: episodeCount,
        feedUrl: feedUrl,
        imageUrl: imageUrl,
        appleId: appleId,
        siteUrl: siteUrl,
        artChecked: artChecked,
      );

  /// 列表里的副标题：分类 · 更新频率，缺哪项省哪项。
  String get meta => [category, schedule].where((x) => x.isNotEmpty).join(' · ');

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'category': category,
        'schedule': schedule,
        'description': description,
        'coverBg': coverBg.toARGB32(),
        'coverFg': coverFg.toARGB32(),
        'circleAt': [circleAt.x, circleAt.y],
        'episodeCount': episodeCount,
        'feedUrl': feedUrl,
        'imageUrl': imageUrl,
        'appleId': appleId,
        if (siteUrl != null) 'siteUrl': siteUrl,
        if (artChecked) 'artChecked': true,
      };

  factory Show.fromJson(Map<String, dynamic> j) => Show(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        category: j['category'] as String,
        schedule: j['schedule'] as String,
        description: j['description'] as String,
        coverBg: Color(j['coverBg'] as int),
        coverFg: Color(j['coverFg'] as int),
        circleAt: Alignment(
          ((j['circleAt'] as List)[0] as num).toDouble(),
          ((j['circleAt'] as List)[1] as num).toDouble(),
        ),
        episodeCount: j['episodeCount'] as int,
        feedUrl: j['feedUrl'] as String?,
        imageUrl: j['imageUrl'] as String?,
        appleId: j['appleId'] as String?,
        siteUrl: j['siteUrl'] as String?,
        artChecked: j['artChecked'] as bool? ?? false,
      );
}

class Chapter {
  const Chapter(this.start, this.title);
  final Duration start;
  final String title;
}

class Episode {
  const Episode({
    required this.id,
    required this.showId,
    required this.number,
    required this.title,
    required this.summary,
    required this.dateLabel,
    required this.duration,
    this.listened = Duration.zero,
    this.downloaded = false,
    this.isNew = false,
    this.sizeMb,
    this.chapters = const [],
    this.playedOn,
    this.audioUrl,
    this.playedAt,
    this.published,
  });

  final String id;
  final String showId;
  final String number;
  final String title;
  final String summary;

  /// 列表里显示的发布日期。RSS 单集由 [published] 按当前语言生成。
  final String dateLabel;

  /// 时长；RSS 里没写时为 0，真实时长以播放器读到的为准。
  final Duration duration;
  final Duration listened;
  final bool downloaded;
  final bool isNew;
  final int? sizeMb;
  final List<Chapter> chapters;

  /// 最近一次收听的日期标签（历史页按它分组）；没听过为 null。
  final String? playedOn;

  /// 音频地址（RSS enclosure）；为 null 时不可播放。
  final String? audioUrl;

  /// 最近一次收听的时间（本地记录）；示例数据里没有。
  final DateTime? playedAt;

  /// 发布时间（RSS pubDate）；示例数据里没有。
  final DateTime? published;

  /// 换一个 id，其余不变（见 rss.dart 的 _keepIds）。
  Episode withId(String id) => _with(id: id);

  Episode copyWith({
    String? dateLabel,
    Duration? listened,
    bool? isNew,
    bool? downloaded,
    int? sizeMb,
    String? playedOn,
    DateTime? playedAt,
  }) =>
      _with(
        id: id,
        dateLabel: dateLabel,
        listened: listened,
        isNew: isNew,
        downloaded: downloaded,
        sizeMb: sizeMb,
        playedOn: playedOn,
        playedAt: playedAt,
      );

  Episode _with({
    required String id,
    String? dateLabel,
    Duration? listened,
    bool? isNew,
    bool? downloaded,
    int? sizeMb,
    String? playedOn,
    DateTime? playedAt,
  }) =>
      Episode(
        id: id,
        showId: showId,
        number: number,
        title: title,
        summary: summary,
        dateLabel: dateLabel ?? this.dateLabel,
        duration: duration,
        listened: listened ?? this.listened,
        downloaded: downloaded ?? this.downloaded,
        isNew: isNew ?? this.isNew,
        sizeMb: sizeMb ?? this.sizeMb,
        chapters: chapters,
        playedOn: playedOn ?? this.playedOn,
        audioUrl: audioUrl,
        playedAt: playedAt ?? this.playedAt,
        published: published,
      );

  /// 合并本地收听记录后的副本。
  Episode withProgress({required Duration listened, required DateTime playedAt, required String playedOn}) =>
      copyWith(listened: listened, playedAt: playedAt, playedOn: playedOn);

  /// 时长未知（0）时不算播完。
  bool get done => duration > Duration.zero && listened >= duration;
  bool get inProgress => listened > Duration.zero && !done;
  Duration get remaining => duration > listened ? duration - listened : Duration.zero;
  String get fullTitle => number.isEmpty ? title : '$number · $title';

  /// 只序列化 RSS 能给出的字段；收听进度另存（见 state/library.dart）。
  Map<String, Object?> toJson() => {
        'id': id,
        'showId': showId,
        'number': number,
        'title': title,
        'summary': summary,
        'durationMs': duration.inMilliseconds,
        'sizeMb': sizeMb,
        'audioUrl': audioUrl,
        'published': published?.millisecondsSinceEpoch,
      };

  factory Episode.fromJson(Map<String, dynamic> j) => Episode(
        id: j['id'] as String,
        showId: j['showId'] as String,
        number: j['number'] as String,
        title: j['title'] as String,
        summary: j['summary'] as String,
        dateLabel: '',
        duration: Duration(milliseconds: j['durationMs'] as int),
        sizeMb: j['sizeMb'] as int?,
        audioUrl: j['audioUrl'] as String?,
        published: j['published'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['published'] as int),
      );
}

/// 一个订阅源：节目信息 + 单集（新的在前）+ 抓取时间。
class Feed {
  const Feed({
    required this.show,
    required this.episodes,
    required this.fetchedAt,
    this.partial = false,
    this.etag,
    this.lastModified,
  });

  final Show show;
  final List<Episode> episodes;
  final DateTime fetchedAt;

  /// 只有最近几集（来自 Apple 目录），完整的 RSS 还没读到。
  final bool partial;

  /// 服务器给的版本标记：下次刷新带上，没变就不用重新下载。
  final String? etag;
  final String? lastModified;

  /// 解析规则变了就加一。2：只收音频、视频，记下网站首页。
  static const _version = 2;

  Feed withShow(Show show) => Feed(
      show: show, episodes: episodes, fetchedAt: fetchedAt, partial: partial, etag: etag, lastModified: lastModified);

  Feed refreshedAt(DateTime time) =>
      Feed(show: show, episodes: episodes, fetchedAt: time, partial: partial, etag: etag, lastModified: lastModified);

  Map<String, Object?> toJson() => {
        'v': _version,
        'show': show.toJson(),
        'episodes': [for (final e in episodes) e.toJson()],
        'fetchedAt': fetchedAt.millisecondsSinceEpoch,
        if (partial) 'partial': true,
        if (etag != null) 'etag': etag,
        if (lastModified != null) 'lastModified': lastModified,
      };

  factory Feed.fromJson(Map<String, dynamic> j) => Feed(
        show: Show.fromJson(j['show'] as Map<String, dynamic>),
        episodes: [for (final e in j['episodes'] as List) Episode.fromJson(e as Map<String, dynamic>)],
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(j['fetchedAt'] as int),
        partial: j['partial'] as bool? ?? false,
        // 旧版本存的内容不全，不带版本标记，下次刷新会完整重读一次。
        etag: j['v'] == _version ? j['etag'] as String? : null,
        lastModified: j['v'] == _version ? j['lastModified'] as String? : null,
      );
}
