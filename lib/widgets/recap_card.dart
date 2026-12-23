import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/recap.dart';
import '../l10n/recap_strings.dart';
import '../state/listen_log.dart';
import '../state/settings.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'block_shapes.dart';

/// 回顾卡的配色（和应用图标同一套画法：深蓝底 + 右上角琥珀大圆）。
const kRecapCardBg = Color(0xFF22303C);
const kRecapCardCircle = Color(0xFFE9B872);

/// 「我的」顶部的收听回顾入口卡：没有按钮。每点一下轻弹一下并轻震，底部声波条长高一点；
/// 0.6 秒内连点三下才打开回顾（像彩蛋，也防误触）。
class RecapCard extends ConsumerStatefulWidget {
  const RecapCard({super.key});

  /// 两次点击之间最长间隔，超过就重新计数。
  static const tapWindow = Duration(milliseconds: 600);

  @override
  ConsumerState<RecapCard> createState() => _RecapCardState();
}

class _RecapCardState extends ConsumerState<RecapCard> with SingleTickerProviderStateMixin {
  late final _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.975).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 0.975, end: 1.008).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.008, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 30),
  ]).animate(_bump);
  int _taps = 0;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    _bump.dispose();
    super.dispose();
  }

  void _onTap(Recap recap, RecapStrings t) {
    _bump.forward(from: 0);
    _reset?.cancel();
    setState(() => _taps++);
    if (_taps >= 3) {
      HapticFeedback.mediumImpact();
      // 等这一下回弹完再翻页。
      _reset = Timer(const Duration(milliseconds: 240), () {
        if (!mounted) return;
        setState(() => _taps = 0);
        if (recap.isEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(t.cardEmptyHint), duration: const Duration(seconds: 2)));
        } else {
          context.push('/recap');
        }
      });
      return;
    }
    HapticFeedback.selectionClick();
    _reset = Timer(RecapCard.tapWindow, () {
      if (mounted) setState(() => _taps = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final recap = ref.watch(recapProvider);
    final t = RecapStrings(ref.watch(settingsProvider.select((s) => s.locale.languageCode == 'en')));
    final maxMonth = recap.months.fold(0.0, (a, b) => a > b ? a : b);
    const white = Colors.white;

    return Semantics(
      button: true,
      label: recap.isEmpty ? t.cardEmpty : t.cardTitle(recap),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onTap(recap, t),
        child: ScaleTransition(
          scale: _scale,
          child: context.colors.block
              ? _BlockFace(recap: recap, t: t, taps: _taps)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: ColoredBox(
                    color: kRecapCardBg,
                    child: Stack(
                      children: [
                        Positioned(
                          right: -50,
                          top: -60,
                          child: Container(
                            width: 170,
                            height: 170,
                            decoration: const BoxDecoration(color: kRecapCardCircle, shape: BoxShape.circle),
                          ),
                        ),
                        // 底部声波条：今年每个月听了多少；每点一下长高一点。
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 0,
                          height: 30,
                          child: Opacity(
                            opacity: 0.22,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: 1 + _taps * 0.18),
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutBack,
                              builder: (_, k, __) => Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (var i = 0; i < 12; i++) ...[
                                    if (i > 0) const SizedBox(width: 3),
                                    Expanded(
                                      child: Container(
                                        height:
                                            30 * k * (maxMonth == 0 ? 0.3 : (0.15 + 0.85 * recap.months[i] / maxMonth)),
                                        decoration: const BoxDecoration(
                                          color: kRecapCardCircle,
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(2)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.cardKicker(recap.year),
                                style: TextStyle(color: white.withValues(alpha: 0.7), fontSize: 12, letterSpacing: 2),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                recap.isEmpty ? t.cardEmpty : t.cardTitle(recap),
                                style: const TextStyle(
                                    color: white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.3),
                              ),
                              const SizedBox(height: 22),
                              if (!recap.isEmpty)
                                Wrap(
                                  spacing: 18,
                                  runSpacing: 8,
                                  children: [
                                    _Stat('${recap.episodes}', t.episodesUnit),
                                    _Stat('${recap.shows}', t.showsUnit),
                                    _Stat('${recap.longestStreak}', t.streakUnit),
                                  ],
                                )
                              else
                                const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 色块外观的卡面：深蓝底，右下角的花边每点一下转一点、长大一点，像要绽开。
class _BlockFace extends StatelessWidget {
  const _BlockFace({required this.recap, required this.t, required this.taps});
  final Recap recap;
  final RecapStrings t;
  final int taps;

  @override
  Widget build(BuildContext context) {
    const tone = BlockTone.blue;
    const d = Duration(milliseconds: 420);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
      child: Stack(
        children: [
          Positioned(
            right: -48,
            bottom: -72,
            child: AnimatedRotation(
              turns: taps / 24,
              duration: d,
              curve: Curves.easeOutBack,
              child: AnimatedScale(
                scale: 1 + taps * 0.14,
                duration: d,
                curve: Curves.easeOutBack,
                child: Flower(size: 176, color: BlockTone.pink.of(context)),
              ),
            ),
          ),
          Positioned(right: 20, top: 18, child: Flower.clover(size: 58, color: BlockTone.sun.of(context))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 72),
                  child: Text(t.cardKicker(recap.year),
                      style: context.text.labelLarge?.copyWith(color: tone.onSoft, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 60),
                  child: Text(recap.isEmpty ? t.cardEmpty : t.cardTitle(recap),
                      style: blockText(27, color: tone.on, height: 1.18)),
                ),
                const SizedBox(height: 30),
                Padding(
                  padding: const EdgeInsets.only(right: 110),
                  child: Text(
                    recap.isEmpty
                        ? ''
                        : '${recap.episodes} ${t.episodesUnit} · ${recap.shows} ${t.showsUnit} · '
                            '${recap.longestStreak} ${t.streakUnit}',
                    style: context.text.labelLarge?.copyWith(color: tone.on, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.unit);
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1.1)),
          const SizedBox(height: 2),
          Text(unit, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
        ],
      );
}
