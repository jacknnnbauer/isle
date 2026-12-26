import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../platform.dart';
import '../state/library.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../state/tones.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';
import 'common.dart';
import 'cover.dart';

/// 色块外观的订阅列表：节目像卡包一样叠着，每张是节目的颜色。
/// 点一张抽出来，露出最新一集；再点进节目页。最后一张本来就露着，点了直接进。
class ShowWallet extends ConsumerStatefulWidget {
  const ShowWallet({super.key, required this.shows, required this.episodes, required this.unplayed});
  final List<Show> shows;
  final List<Episode> episodes;

  /// 节目 id → 未播集数。
  final Map<String, int> unplayed;

  @override
  ConsumerState<ShowWallet> createState() => _ShowWalletState();
}

class _ShowWalletState extends ConsumerState<ShowWallet> {
  static const _peek = 72.0;
  static const _height = 152.0;

  /// 抽出来的那张（节目 id）。
  String? _open;

  @override
  Widget build(BuildContext context) {
    final shows = widget.shows;
    if (isDesktop) return _grid(shows);
    final open = shows.indexWhere((s) => s.id == _open);
    double top(int i) => i * _peek + (open >= 0 && i > open ? _height - _peek + 6 : 0);
    return AnimatedContainer(
      duration: Motion.dock,
      curve: Motion.curve,
      height: top(shows.length - 1) + _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shows.length; i++)
            AnimatedPositioned(
              key: ValueKey(shows[i].id),
              duration: Motion.dock,
              curve: Motion.curve,
              // 不能比正文宽：外面切 Tab 的动画会按正文宽度裁切，两侧圆角会被切平。
              left: 0,
              right: 0,
              top: math.max(0, top(i)),
              height: _height,
              child: _card(shows[i], shown: i == open || i == shows.length - 1),
            ),
        ],
      ),
    );
  }

  /// 有单集的节目。
  late Set<String> _withAudio = {for (final e in widget.episodes) e.showId};

  @override
  void didUpdateWidget(ShowWallet old) {
    super.didUpdateWidget(old);
    if (!identical(old.episodes, widget.episodes)) _withAudio = {for (final e in widget.episodes) e.showId};
  }

  /// 只有文章的订阅源没有单集，不能写成「已听完」。
  String _status(S s, Show show, int count) => count > 0
      ? s.unplayed(count)
      : _withAudio.contains(show.id)
          ? s.allListened
          : s.noAudio;

  /// 电脑版一眼看全：每档一个色块，大封面在上，名字在下。
  Widget _grid(List<Show> shows) {
    final s = ref.watch(stringsProvider);
    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 210,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.76,
      ),
      itemCount: shows.length,
      itemBuilder: (context, i) {
        final show = shows[i];
        final tone = toneOf(ref, show);
        final count = widget.unplayed[show.id] ?? 0;
        return Semantics(
          button: true,
          child: Clickable(
            onTap: () => openShow(context, show.id),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(builder: (_, box) => Cover(show: show, size: box.maxWidth, radius: Radii.dock - 12)),
                  const Spacer(),
                  Text(show.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(17, color: tone.on, height: 1.2)),
                  Text(_status(s, show, count),
                      maxLines: 1,
                      style: context.text.bodySmall?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _card(Show show, {required bool shown}) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final tone = toneOf(ref, show);
    final count = widget.unplayed[show.id] ?? 0;
    final latest = widget.episodes.ofShow(show.id).firstOrNull;
    final status = _status(s, show, count);
    return Semantics(
      button: true,
      expanded: shown,
      child: Clickable(
        onTap: () {
          if (shown) return openShow(context, show.id);
          HapticFeedback.selectionClick();
          setState(() => _open = show.id);
        },
        child: Container(
          decoration: BoxDecoration(
            color: tone.of(context),
            borderRadius: BorderRadius.circular(Radii.dock),
            // 用页面底色描一圈：相邻两档节目颜色相同时也分得开。
            boxShadow: [BoxShadow(color: c.bg, spreadRadius: 3)],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              SizedBox(
                height: _peek - 6,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(show.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(25, color: tone.on)),
                    ),
                    const SizedBox(width: 10),
                    Text(status, style: context.text.bodySmall?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              // 被盖住的内容不参与点击和读屏。
              if (latest != null)
                ExcludeSemantics(
                  excluding: !shown,
                  child: AnimatedOpacity(
                    opacity: shown ? 1 : 0,
                    duration: Motion.state,
                    child: Row(
                      children: [
                        Cover(show: show, size: 56, radius: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(latest.fullTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelLarge?.copyWith(color: tone.on, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 10),
                        IgnorePointer(
                          ignoring: !shown,
                          child: MorphPlayButton(
                            width: 64,
                            height: 50,
                            iconSize: 28,
                            playing: false,
                            label: s.play,
                            color: tone.button(context),
                            iconColor: tone.onButton,
                            onTap: () {
                              ref.read(playerProvider.notifier).play(latest);
                              openPlayer(context);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
