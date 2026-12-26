import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/show_notes.dart';
import '../state/player.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// 排好版的单集简介。时间轴点一行就从那里开始听，正在听的那行高亮。
/// [active] / [onActive] 是高亮的底色和字色。
class ShowNotes extends ConsumerStatefulWidget {
  const ShowNotes({super.key, required this.episode, required this.active, required this.onActive});
  final Episode episode;
  final Color active;
  final Color onActive;

  @override
  ConsumerState<ShowNotes> createState() => _ShowNotesState();
}

class _ShowNotesState extends ConsumerState<ShowNotes> {
  late List<NoteBlock> _blocks = parseShowNotes(widget.episode.summary);

  @override
  void didUpdateWidget(ShowNotes old) {
    super.didUpdateWidget(old);
    if (old.episode.summary != widget.episode.summary) _blocks = parseShowNotes(widget.episode.summary);
  }

  /// 第一段时间轴（后面「猜你想看」之类里的时间点不参与高亮）。
  late (int, int) _line;

  void _findLine() {
    final from = _blocks.indexWhere((b) => b is NoteTime);
    var to = from;
    while (to >= 0 && to < _blocks.length && _blocks[to] is NoteTime) {
      to++;
    }
    _line = (from, to);
  }

  void _playFrom(Duration start) {
    final np = ref.read(playerProvider);
    final player = ref.read(playerProvider.notifier);
    if (np.episode?.id != widget.episode.id) return player.play(widget.episode, from: start);
    player.seek(start);
    if (!np.playing) player.toggle();
  }

  static bool _short(NoteBlock b) => b is NoteText && b.text.length + (b.label?.length ?? 0) < 30;

  double _gap(NoteBlock? before, NoteBlock b) {
    if (before == null) return 0;
    if (b is NoteHeading) return 28;
    if (before is NoteHeading) return 10;
    if (before is NoteTime && b is NoteTime) return 0;
    if (before is NoteBullet && b is NoteBullet || _short(before) && _short(b)) return 6;
    return 16;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = widget.episode;
    final body = context.text.bodyLarge?.copyWith(color: c.textSecondary, height: 1.75);
    if (_blocks.isEmpty) {
      return Text(ref.watch(stringsProvider).noShowNotes, style: body?.copyWith(color: c.textTertiary));
    }
    _findLine();
    final (from, to) = _line;
    final now = ref.watch(playerProvider.select((p) {
      if (p.episode?.id != e.id) return -1;
      var at = -1;
      for (var i = from; i >= 0 && i < to; i++) {
        if ((_blocks[i] as NoteTime).start <= p.position) at = i;
      }
      return at;
    }));
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, b) in _blocks.indexed)
            Padding(
              padding: EdgeInsets.only(top: _gap(i == 0 ? null : _blocks[i - 1], b)),
              child: switch (b) {
                NoteHeading() => Text(b.text,
                    style: c.block
                        ? blockText(19, color: c.textPrimary, height: 1.3)
                        : context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                NoteTime() => _TimeRow(
                    block: b,
                    on: i == now,
                    active: widget.active,
                    onActive: widget.onActive,
                    onTap: e.audioUrl == null || (e.duration > Duration.zero && b.start >= e.duration)
                        ? null
                        : () => _playFrom(b.start),
                  ),
                NoteBullet() => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 20, child: Text('•', style: body)),
                      Expanded(child: Text(b.text, style: body)),
                    ],
                  ),
                NoteText(:final label) => Text.rich(
                    TextSpan(children: [
                      if (label != null)
                        TextSpan(
                            text: RegExp(r'[\u4e00-\u9fff]').hasMatch(label) ? '$label：' : '$label: ',
                            style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700)),
                      TextSpan(text: b.text),
                    ]),
                    style: body,
                  ),
              },
            ),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.block,
    required this.on,
    required this.active,
    required this.onActive,
    required this.onTap,
  });
  final NoteTime block;
  final bool on;
  final Color active;
  final Color onActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.text.bodyLarge?.copyWith(color: on ? onActive : c.textPrimary, height: 1.5);
    // 底色比文字宽出去一点，文字仍和正文左对齐。
    return Semantics(
      button: onTap != null,
      selected: on,
      child: Clickable(
        hover: on ? Hover.none : Hover.row,
        onTap: onTap == null ? null : withTick(onTap!),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -10,
              right: -10,
              top: 0,
              bottom: 0,
              child: AnimatedContainer(
                duration: Motion.state,
                decoration: BoxDecoration(
                  color: active.withValues(alpha: on ? 1 : 0),
                  borderRadius: BorderRadius.circular(c.block ? 16 : 12),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 78,
                    child: Text(formatClock(block.start),
                        style: style?.copyWith(
                            color: on ? onActive : c.accentText,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                  Expanded(
                    child: Text(block.text, style: style?.copyWith(fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
