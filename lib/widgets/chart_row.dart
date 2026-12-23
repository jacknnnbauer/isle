import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../state/library.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'cover.dart';
import 'feed_actions.dart';

/// 榜单行：名次、封面、节目名与分类、订阅按钮。整行（含封面）点了进节目，订阅按钮单独响应。
class ChartRow extends ConsumerStatefulWidget {
  const ChartRow({super.key, this.rank, required this.show});

  /// 名次；为 null 时不显示（如编辑精选合集里的节目）。
  final int? rank;
  final Show show;

  @override
  ConsumerState<ChartRow> createState() => _ChartRowState();
}

class _ChartRowState extends ConsumerState<ChartRow> {
  /// 榜单节目第一次订阅要先读 RSS，期间按钮转圈。
  bool _busy = false;

  Future<void> _toggle() async {
    setState(() => _busy = true);
    try {
      await toggleSubscribeAny(context, ref, widget.show);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final subs = ref.watch(subscriptionsProvider);
    final c = context.colors;
    final show = widget.show;
    final rank = widget.rank;
    final on = subs.contains(show.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.page),
      child: SizedBox(
        height: 72,
        child: Row(
          children: [
            if (rank != null) ...[
              if (c.block)
                SizedBox(
                  width: 34,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$rank', style: blockText(36, color: c.textPrimary)),
                  ),
                )
              else
                SizedBox(
                  width: 20,
                  child: Text('$rank',
                      textAlign: TextAlign.center,
                      style: context.text.titleSmall?.copyWith(color: rank <= 3 ? c.accent : c.textTertiary)),
                ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openAnyShow(context, ref, show),
                child: Row(
                  children: [
                    Cover(show: show, size: 56, radius: c.block ? 18 : 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(show.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                          Text(show.meta.isNotEmpty ? show.meta : show.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: Space.s),
            Semantics(
              button: true,
              toggled: on,
              label: on ? s.subscribed : s.subscribe,
              child: GestureDetector(
                onTap: _busy ? null : _toggle,
                child: AnimatedContainer(
                  duration: Motion.state,
                  curve: Motion.curve,
                  width: Space.minTap,
                  height: Space.minTap,
                  decoration: BoxDecoration(
                    color: c.block && on ? BlockTone.sun.of(context) : c.surface,
                    borderRadius: BorderRadius.circular(c.block && !on ? 22 : 14),
                    border: c.block ? null : Border.all(color: c.divider),
                  ),
                  child: _busy
                      ? Padding(
                          padding: const EdgeInsets.all(13),
                          child: CircularProgressIndicator(strokeWidth: 2, color: c.textTertiary),
                        )
                      : Icon(on ? Icons.check_rounded : Icons.add_rounded,
                          size: 20, color: on ? (c.block ? kInk : c.accent) : c.textPrimary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
