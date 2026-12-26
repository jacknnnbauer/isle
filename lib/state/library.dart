import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/sample_data.dart';
import '../sync/backend.dart';
import 'downloads.dart';
import 'feeds.dart';
import 'settings.dart';
import 'storage.dart';

/// 已订阅节目 id，存在本地。
class SubscriptionsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final saved = ref.read(prefsProvider).getStringList(StoreKeys.subscriptions);
    // 首次安装：示例数据模式（自动测试）下带三个示例订阅，正式运行从空的资料库开始。
    return saved?.toSet() ?? (showDemoContent ? {'slow', 'breath', 'lib'} : <String>{});
  }

  bool isSubscribed(String id) => state.contains(id);

  void toggle(String id) {
    final on = !state.contains(id);
    _set(id, on);
    _record([id], on);
  }

  /// 一次订阅好几个（导入时），已订阅的跳过；只存一次盘。
  void addAll(Iterable<String> ids) {
    final added = ids.where((id) => !state.contains(id)).toList();
    if (added.isEmpty) return;
    state = {...state, ...added};
    ref.read(prefsProvider).setStringList(StoreKeys.subscriptions, state.toList());
    _record(added, true);
  }

  void _record(Iterable<String> ids, bool on) {
    // RSS 节目记一笔变更（含取消），供登录后同步；示例节目没有 RSS 地址，不参与同步。
    final now = DateTime.now();
    final records = [
      for (final id in ids)
        if (showById(id) case final show when show.id == id && show.feedUrl != null)
          SubRecord(showId: id, feedUrl: show.feedUrl!, title: show.title, on: on, at: now),
    ];
    if (records.isNotEmpty) ref.read(subscriptionLogProvider.notifier).merge(records);
  }

  /// 同步下来的变更：只改本地状态，不再记变更（否则会被当成本机的新改动推回去）。
  void applyRemote(String id, bool on) {
    if (state.contains(id) != on) _set(id, on);
  }

  void _set(String id, bool on) {
    final next = {...state};
    on ? next.add(id) : next.remove(id);
    state = next;
    ref.read(prefsProvider).setStringList(StoreKeys.subscriptions, next.toList());
  }
}

/// 每个 RSS 节目最近一次订阅 / 取消订阅的记录，按节目 id。同步时按时间取较新的一方。
class SubscriptionLogNotifier extends Notifier<Map<String, SubRecord>> {
  @override
  Map<String, SubRecord> build() {
    final raw = ref.read(prefsProvider).getString(StoreKeys.subscriptionLog);
    if (raw == null) return const {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: SubRecord.fromJson(e.value as Map<String, dynamic>),
      };
    } on Object {
      return const {};
    }
  }

  void merge(Iterable<SubRecord> records) {
    state = {...state, for (final r in records) r.showId: r};
    ref.read(prefsProvider).setString(
          StoreKeys.subscriptionLog,
          jsonEncode({for (final e in state.entries) e.key: e.value.toJson()}),
        );
  }
}

final subscriptionLogProvider =
    NotifierProvider<SubscriptionLogNotifier, Map<String, SubRecord>>(SubscriptionLogNotifier.new);

final subscriptionsProvider = NotifierProvider<SubscriptionsNotifier, Set<String>>(SubscriptionsNotifier.new);

/// 一集的收听记录：听到哪里、最后一次听的时间。
typedef ListenRecord = ({Duration position, DateTime at});

/// 每集收听进度，存在本地。由播放器写入，列表页读取。
class ProgressNotifier extends Notifier<Map<String, ListenRecord>> {
  @override
  Map<String, ListenRecord> build() {
    final raw = ref.read(prefsProvider).getString(StoreKeys.progress);
    if (raw == null) return const {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          e.key: (
            position: Duration(milliseconds: (e.value as List)[0] as int),
            at: DateTime.fromMillisecondsSinceEpoch((e.value as List)[1] as int),
          ),
      };
    } on Object {
      return const {};
    }
  }

  void save(String episodeId, Duration position, {DateTime? at}) {
    final old = state[episodeId];
    // 位置没变就不写，避免暂停状态下反复写入。
    if (old != null && old.position == position) return;
    state = {...state, episodeId: (position: position, at: at ?? DateTime.now())};
    _persist();
  }

  /// 同步下来的进度：每集只在云端那条更新时才覆盖本地。返回实际采用的条数。
  int mergeRemote(Map<String, ListenRecord> remote) {
    final newer = {
      for (final e in remote.entries)
        if (state[e.key] == null || e.value.at.isAfter(state[e.key]!.at)) e.key: e.value,
    };
    if (newer.isEmpty) return 0;
    state = {...state, ...newer};
    _persist();
    return newer.length;
  }

  void _persist() {
    ref.read(prefsProvider).setString(
          StoreKeys.progress,
          jsonEncode({
            for (final e in state.entries) e.key: [e.value.position.inMilliseconds, e.value.at.millisecondsSinceEpoch],
          }),
        );
  }
}

final progressProvider = NotifierProvider<ProgressNotifier, Map<String, ListenRecord>>(ProgressNotifier.new);

/// 页面用的单集列表：RSS 订阅源的单集（按发布时间新的在前）+ 示例单集，合并本地收听进度。
final episodesProvider = Provider<List<Episode>>((ref) {
  final feeds = ref.watch(feedsProvider);
  final progress = ref.watch(progressProvider);
  final downloads = ref.watch(downloadsProvider);
  final s = ref.watch(stringsProvider);
  final now = DateTime.now();
  Episode withDownload(Episode e) => switch (downloads[e.id]) {
        final r? when r.done => e.copyWith(
            downloaded: true,
            sizeMb: r.bytes == null ? null : (r.bytes! / (1024 * 1024)).round(),
          ),
        _ => e,
      };
  final rss = [
    for (final f in feeds.values)
      for (final e in f.episodes)
        e.copyWith(
          dateLabel: e.published == null ? '' : s.dayLabel(e.published!, now),
          // 3 天内发布、还没听过的标「新」。
          isNew: e.published != null && now.difference(e.published!).inDays < 3 && !progress.containsKey(e.id),
        ),
  ]..sort((a, b) => (b.published ?? noDate).compareTo(a.published ?? noDate));
  return [
    for (final e in [...rss, if (ref.watch(showSamplesProvider)) ...sampleEpisodes].map(withDownload))
      if (progress[e.id] case final r?)
        e.withProgress(listened: r.position, playedAt: r.at, playedOn: s.dayLabel(r.at, now))
      else
        e,
  ];
});

/// 某个节目的单集（按列表原有顺序，新的在前）。
extension EpisodeListX on List<Episode> {
  List<Episode> ofShow(String showId) => where((e) => e.showId == showId).toList();
}

/// 最近搜索（最多 8 条，新的在前），存在本地。
class RecentSearchesNotifier extends Notifier<List<String>> {
  static const _max = 8;

  /// 还没搜过时的示例词只在中文界面显示（同示例节目）；搜过之后用真实记录，不分语言。
  @override
  List<String> build() =>
      ref.read(prefsProvider).getStringList(StoreKeys.recentSearches) ??
      (ref.watch(showSamplesProvider) ? const ['慢变量', '睡眠', '设计思维', '播客制作'] : const []);

  void add(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    _set([q, ...state.where((x) => x != q)].take(_max).toList());
  }

  void remove(String query) => _set(state.where((x) => x != query).toList());
  void clear() => _set(const []);

  void _set(List<String> next) {
    state = next;
    ref.read(prefsProvider).setStringList(StoreKeys.recentSearches, next);
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearchesNotifier, List<String>>(RecentSearchesNotifier.new);

/// 待播队列：单集 id，按加入顺序。一集播完后先放队列里的（见 PlayerNotifier），播放过的自动移出。
/// 只存在本机，不参与同步。
class QueueNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsProvider).getStringList(StoreKeys.queue) ?? const [];

  bool contains(String episodeId) => state.contains(episodeId);

  void add(String episodeId) {
    if (state.contains(episodeId)) return;
    _set([...state, episodeId]);
  }

  /// 一组单集排到队首（保持给定顺序），已在队列里的挪过来不重复。
  void putFirst(List<String> episodeIds) => _set([...episodeIds, ...state.where((x) => !episodeIds.contains(x))]);

  void remove(String episodeId) {
    if (!state.contains(episodeId)) return;
    _set(state.where((x) => x != episodeId).toList());
  }

  /// 取出队首第一集还在的单集（取消订阅等原因找不到的顺手清掉）。
  Episode? takeNext(List<Episode> episodes) {
    final byId = {for (final e in episodes) e.id: e};
    for (var i = 0; i < state.length; i++) {
      final e = byId[state[i]];
      if (e != null && e.audioUrl != null) {
        _set(state.sublist(i + 1));
        return e;
      }
    }
    if (state.isNotEmpty) _set(const []);
    return null;
  }

  void _set(List<String> next) {
    state = next;
    ref.read(prefsProvider).setStringList(StoreKeys.queue, next);
  }
}

final queueProvider = NotifierProvider<QueueNotifier, List<String>>(QueueNotifier.new);

/// 资料库里订阅节目的排序。
enum LibrarySort { recent, title, unplayed }

class LibrarySortNotifier extends Notifier<LibrarySort> {
  @override
  LibrarySort build() {
    final saved = ref.read(prefsProvider).getString(StoreKeys.librarySort);
    return LibrarySort.values.where((x) => x.name == saved).firstOrNull ?? LibrarySort.recent;
  }

  void set(LibrarySort sort) {
    state = sort;
    ref.read(prefsProvider).setString(StoreKeys.librarySort, sort.name);
  }
}

final librarySortProvider = NotifierProvider<LibrarySortNotifier, LibrarySort>(LibrarySortNotifier.new);

/// 按 [sort] 排好的节目列表。最近更新：按最新一集的发布时间，示例节目没有日期排在后面；
/// 未听最多：按还没开始听的集数。并列时按名称。
List<Show> sortShows(List<Show> shows, List<Episode> episodes, LibrarySort sort) {
  final latest = <String, DateTime>{};
  final unplayed = <String, int>{};
  for (final e in episodes) {
    if (e.published case final d? when d.isAfter(latest[e.showId] ?? noDate)) latest[e.showId] = d;
    if (e.listened == Duration.zero) unplayed[e.showId] = (unplayed[e.showId] ?? 0) + 1;
  }
  int byTitle(Show a, Show b) => a.title.toLowerCase().compareTo(b.title.toLowerCase());
  int compare(Show a, Show b) => switch (sort) {
        LibrarySort.recent => (latest[b.id] ?? noDate).compareTo(latest[a.id] ?? noDate),
        LibrarySort.unplayed => (unplayed[b.id] ?? 0).compareTo(unplayed[a.id] ?? 0),
        LibrarySort.title => 0,
      };
  return [...shows]..sort((a, b) {
      final c = compare(a, b);
      return c != 0 ? c : byTitle(a, b);
    });
}
