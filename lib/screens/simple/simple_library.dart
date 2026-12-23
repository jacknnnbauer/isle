import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sample_data.dart';
import '../../state/feeds.dart';
import '../../state/library.dart';
import '../../state/player.dart';
import '../../state/settings.dart';
import '../../theme/tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/cover.dart';
import '../../widgets/scroll_hide_dock.dart';

/// 简洁模式资料库：节目 / 下载 / 历史，纯文字列表，无播放列表。
class SimpleLibraryPage extends ConsumerStatefulWidget {
  const SimpleLibraryPage({super.key});

  @override
  ConsumerState<SimpleLibraryPage> createState() => _SimpleLibraryPageState();
}

class _SimpleLibraryPageState extends ConsumerState<SimpleLibraryPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final subs = ref.watch(subscriptionsProvider);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final tabs = [s.shows, s.tabDownloads, s.tabHistory];
    final all = ref.watch(episodesProvider);
    final downloads = all.where((e) => e.downloaded).toList();
    int unplayed(String showId) => all.ofShow(showId).where((e) => e.listened == Duration.zero).length;

    final List<Widget> rows = switch (_tab) {
      0 => [
          // 和丰富模式共用同一个排序设置（简洁模式不放排序按钮）。
          for (final show in sortShows(
            ref.watch(showsProvider).where((x) => subs.contains(x.id)).toList(),
            all,
            ref.watch(librarySortProvider),
          ))
            _Line(
              leading: Cover(show: show, size: 40, radius: 10),
              title: show.title,
              trailing: unplayed(show.id) > 0 ? s.unplayed(unplayed(show.id)) : s.allListened,
              trailingMuted: unplayed(show.id) == 0,
              chevron: true,
              onTap: () => openShow(context, show.id),
            ),
        ],
      1 => [
          for (final e in downloads)
            _Line(
              title: e.fullTitle,
              subtitle: '${showById(e.showId).title} · ${e.sizeMb ?? 0} MB',
              onTap: () => openEpisode(context, e.id),
              onPlay: () {
                ref.read(playerProvider.notifier).play(e);
                context.push('/player');
              },
            ),
          if (downloads.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                s.downloadsSummary(downloads.length, downloads.fold<int>(0, (n, e) => n + (e.sizeMb ?? 0))),
                style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400),
              ),
            ),
        ],
      _ => [
          for (final e in all.where((e) => e.listened > Duration.zero))
            _Line(
              title: e.fullTitle,
              subtitle: e.done ? s.played : s.remaining(e.remaining.inMinutes),
              progress: e.listened.inSeconds / e.duration.inSeconds,
              onTap: () => openEpisode(context, e.id),
              onPlay: () {
                ref.read(playerProvider.notifier).play(e);
                context.push('/player');
              },
            ),
        ],
    };

    return ColoredBox(
      color: c.bgSimple,
      child: ScrollHideDock(
        child: ListView(
          padding: EdgeInsets.fromLTRB(Space.pageSimple, top + 12, Space.pageSimple, 120),
          children: [
            Text(s.library, style: context.text.headlineMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = i),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: Text(tabs[i],
                              style: context.text.bodyLarge?.copyWith(
                                fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500,
                                color: _tab == i ? c.textPrimary : c.textTertiary,
                              )),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...rows,
            if (rows.isEmpty && _tab > 0)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(_tab == 1 ? s.emptyDownloadsBody : s.emptyHistoryBody,
                    style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingMuted = false,
    this.chevron = false,
    this.progress,
    this.onTap,
    this.onPlay,
  });
  final String title;
  final bool trailingMuted;
  final bool chevron;
  final String? subtitle;
  final Widget? leading;
  final String? trailing;
  final double? progress;
  final VoidCallback? onTap;

  /// 有值时行尾显示描边播放圆键：整行点了看详情，点它直接播放。
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(140)))),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                  if (progress != null) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 2,
                      color: c.textPrimary,
                      backgroundColor: c.segmentTrack,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              Text(trailing!,
                  style: context.text.bodySmall?.copyWith(
                    color: trailingMuted ? c.textTertiary : c.accentText,
                    fontWeight: FontWeight.w400,
                  )),
            if (chevron) Icon(Icons.chevron_right_rounded, size: 20, color: c.textTertiary),
            if (onPlay != null) ...[
              const SizedBox(width: 14),
              Semantics(
                button: true,
                label: AppLocalizations.of(context).play,
                child: GestureDetector(
                  onTap: onPlay,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.divider)),
                    child: Icon(Icons.play_arrow_rounded, size: 20, color: c.textPrimary),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
