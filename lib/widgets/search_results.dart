import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/remote.dart';
import '../data/rss.dart';
import '../data/sample_data.dart';
import '../state/feeds.dart';
import '../state/library.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'cover.dart';
import 'feed_actions.dart';

/// 搜索范围：对应搜索页的「全部 / 节目 / 单集 / 主播」。
enum SearchScope { all, shows, episodes, hosts }

/// 搜索结果：先列本地的（订阅 / 示例节目、已读过的单集），再列在线搜索结果。
/// 「全部」= 节目 + 单集；「主播」只按主播 / 出品方名字搜节目。
/// 丰富模式与简洁模式共用，[simple] 只影响样式（简洁模式没有范围选择，用「全部」）。
class SearchResults extends ConsumerStatefulWidget {
  const SearchResults({super.key, required this.query, this.scope = SearchScope.all, this.simple = false});
  final String query;
  final SearchScope scope;
  final bool simple;

  @override
  ConsumerState<SearchResults> createState() => _SearchResultsState();
}

typedef _Online = ({List<SearchResult> shows, List<EpisodeHit> episodes});

class _SearchResultsState extends ConsumerState<SearchResults> {
  late Future<_Online> _online;

  bool get _wantShows => widget.scope != SearchScope.episodes;
  bool get _wantEpisodes => widget.scope == SearchScope.all || widget.scope == SearchScope.episodes;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void didUpdateWidget(SearchResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query || old.scope != widget.scope) _search();
  }

  void _search() {
    final english = ref.read(settingsProvider).locale.languageCode == 'en';
    final api = ref.read(searchProvider);
    final shows = _wantShows
        ? api.search(widget.query, english: english, byAuthor: widget.scope == SearchScope.hosts)
        : Future.value(const <SearchResult>[]);
    final episodes =
        _wantEpisodes ? api.searchEpisodes(widget.query, english: english) : Future.value(const <EpisodeHit>[]);
    _online = Future.wait([shows, episodes])
        .then((r) => (shows: r[0] as List<SearchResult>, episodes: r[1] as List<EpisodeHit>));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final q = widget.query.toLowerCase();
    final hosts = widget.scope == SearchScope.hosts;
    final local = [
      if (_wantShows)
        for (final show in ref.watch(showsProvider))
          if ((!hosts && show.title.toLowerCase().contains(q)) || show.author.toLowerCase().contains(q)) show,
    ];
    final localIds = {for (final x in local) x.id};
    final localEpisodes = [
      if (_wantEpisodes)
        for (final e in ref.watch(episodesProvider))
          if (e.title.toLowerCase().contains(q)) e,
    ].take(20).toList();
    // RSS 单集的 showId 就是 showIdFor(feedUrl)，在线结果按「节目 + 标题」去掉本地已经列出的。
    final localEpisodeTitles = {for (final e in localEpisodes) '${e.showId}|${e.title}'};
    final pad = widget.simple ? Space.pageSimple : Space.page;
    final now = DateTime.now();

    return FutureBuilder<_Online>(
      future: _online,
      builder: (context, snap) {
        final online = [
          for (final r in snap.data?.shows ?? const <SearchResult>[])
            if (!localIds.contains(showIdFor(r.feedUrl))) r,
        ];
        final onlineEpisodes = [
          for (final h in snap.data?.episodes ?? const <EpisodeHit>[])
            if (!localEpisodeTitles.contains('${showIdFor(h.feedUrl)}|${h.title}')) h,
        ];
        final waiting = snap.connectionState != ConnectionState.done;
        final nothing = local.isEmpty && online.isEmpty && localEpisodes.isEmpty && onlineEpisodes.isEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final show in local) _ResultTile(show: show, simple: widget.simple, pad: pad),
            for (final r in online)
              _ResultTile(
                show: previewShow(
                  feedUrl: r.feedUrl,
                  appleId: r.itunesId,
                  title: r.title,
                  author: r.author,
                  category: r.category,
                  imageUrl: r.imageUrl,
                  episodeCount: r.episodeCount,
                ),
                simple: widget.simple,
                pad: pad,
              ),
            // 本地单集点了直接播放；在线单集先读取所属节目再进节目页（单集 id 要以 RSS 为准，进度才对得上）。
            for (final e in localEpisodes)
              _EpisodeTile(
                show: showById(e.showId),
                title: e.fullTitle,
                meta: [showById(e.showId).title, e.dateLabel].where((x) => x.isNotEmpty).join(' · '),
                simple: widget.simple,
                pad: pad,
                onTap: () => openEpisode(context, e.id),
              ),
            for (final h in onlineEpisodes)
              _EpisodeTile(
                show: previewShow(feedUrl: h.feedUrl, title: h.showTitle, imageUrl: h.imageUrl),
                title: h.title,
                meta: [
                  h.showTitle,
                  if (h.published case final d?) s.dayLabel(d.toLocal(), now),
                  if (h.duration.inMinutes > 0) s.minutes(h.duration.inMinutes),
                ].where((x) => x.isNotEmpty).join(' · '),
                simple: widget.simple,
                pad: pad,
                onTap: () => openEpisodeHit(context, ref, h),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 24, pad, 0),
              child: waiting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary)),
                        const SizedBox(width: 10),
                        Text(s.searching, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                      ],
                    )
                  : snap.hasError
                      ? Column(
                          children: [
                            Text(feedErrorText(s, snap.error!),
                                textAlign: TextAlign.center,
                                style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                            TextButton(
                              onPressed: () => setState(_search),
                              style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: c.accent),
                              child: Text(s.retry),
                            ),
                          ],
                        )
                      : nothing
                          ? Text(s.noResults,
                              textAlign: TextAlign.center,
                              style: context.text.bodyMedium?.copyWith(color: c.textTertiary))
                          : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}

/// 单集结果：小封面 + 标题 + 「节目 · 日期 · 时长」。
class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.show,
    required this.title,
    required this.meta,
    required this.simple,
    required this.pad,
    required this.onTap,
  });

  final Show show;
  final String title;
  final String meta;
  final bool simple;
  final double pad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        margin: EdgeInsets.symmetric(horizontal: pad),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: c.block
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(simple ? 140 : 255)))),
        child: Row(
          children: [
            Cover(show: show, size: simple ? 44 : 56, radius: simple ? 10 : (c.block ? 18 : 14)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(fontWeight: simple ? FontWeight.w600 : FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
            const SizedBox(width: Space.s),
            Icon(Icons.play_circle_outline_rounded, size: 26, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends ConsumerStatefulWidget {
  const _ResultTile({required this.show, required this.simple, required this.pad});
  final Show show;
  final bool simple;
  final double pad;

  @override
  ConsumerState<_ResultTile> createState() => _ResultTileState();
}

class _ResultTileState extends ConsumerState<_ResultTile> {
  bool _busy = false;

  Future<void> _open() => openAnyShow(context, ref, widget.show);

  Future<void> _toggleSubscribe() async {
    setState(() => _busy = true);
    try {
      await toggleSubscribeAny(context, ref, widget.show);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 简洁模式：文字胶囊「订阅 / 已订阅」。
  Widget _pill(BuildContext context, bool on) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    return SizedBox(
      height: Space.minTap,
      child: Center(
        child: AnimatedContainer(
          duration: Motion.state,
          height: 36,
          constraints: const BoxConstraints(minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.transparent : c.textPrimary,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? c.divider : c.textPrimary),
          ),
          child: _busy
              ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: c.bg))
              : Text(on ? s.subscribed : s.subscribe,
                  style:
                      context.text.bodySmall?.copyWith(color: on ? c.textTertiary : c.bg, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final show = widget.show;
    final subscribed = ref.watch(subscriptionsProvider).contains(show.id);
    final simple = widget.simple;
    return InkWell(
      onTap: _open,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        margin: EdgeInsets.symmetric(horizontal: widget.pad),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: c.block
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(simple ? 140 : 255)))),
        child: Row(
          children: [
            Cover(show: show, size: simple ? 44 : 56, radius: simple ? 10 : (c.block ? 18 : 14)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(show.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(fontWeight: simple ? FontWeight.w600 : FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(s.searchResultMeta(show.author, show.episodeCount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
            const SizedBox(width: Space.s),
            Semantics(
              button: true,
              toggled: subscribed,
              label: subscribed ? s.subscribed : s.subscribe,
              child: GestureDetector(
                onTap: _busy ? null : _toggleSubscribe,
                child: simple
                    ? _pill(context, subscribed)
                    : Container(
                        width: Space.minTap,
                        height: Space.minTap,
                        decoration: BoxDecoration(
                          color: simple ? null : (c.block && subscribed ? BlockTone.sun.of(context) : c.surface),
                          borderRadius: BorderRadius.circular(simple || (c.block && !subscribed) ? 22 : 14),
                          border: c.block ? null : Border.all(color: c.divider),
                        ),
                        child: _busy
                            ? Padding(
                                padding: const EdgeInsets.all(13),
                                child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary),
                              )
                            : Icon(subscribed ? Icons.check_rounded : Icons.add_rounded,
                                size: 20,
                                color: subscribed
                                    ? (simple ? c.textPrimary : (c.block ? kInk : c.accent))
                                    : c.textPrimary),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
