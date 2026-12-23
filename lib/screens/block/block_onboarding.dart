import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/settings.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';

/// 「色块」外观的引导页：八个话题八种颜色，挑中的弹成小圆角。
/// 和经典版一样整页不滚动，按钮固定在底部；色块平分中间的高度。
class BlockOnboardingPage extends ConsumerWidget {
  const BlockOnboardingPage({super.key});

  /// 与 [SX.topics] 一一对应。
  static const tones = [
    BlockTone.sky,
    BlockTone.green,
    BlockTone.tomato,
    BlockTone.sun,
    BlockTone.blue,
    BlockTone.lime,
    BlockTone.pink,
    BlockTone.lilac,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final selected = ref.watch(settingsProvider.select((x) => x.topics));
    final c = context.colors;
    final media = MediaQuery.of(context);
    final compact = media.size.height < 700;
    Widget tile(int i) => TopicBlock(
          label: s.topics[i],
          tone: tones[i],
          selected: selected.contains(i),
          onTap: () => ref.read(settingsProvider.notifier).toggleTopic(i),
        );
    return MediaQuery(
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: compact ? 14 : 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(s.pickTopicsTitle, style: blockText(compact ? 34 : 40, color: c.textPrimary)),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(s.pickTopicsBody, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                ),
                SizedBox(height: compact ? 14 : 20),
                for (var row = 0; row < 4; row++) ...[
                  if (row > 0) const SizedBox(height: 8),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: tile(row * 2)),
                        const SizedBox(width: 8),
                        Expanded(child: tile(row * 2 + 1)),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: compact ? 14 : 20),
                Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ref.read(settingsProvider.notifier).completeOnboarding();
                      context.go('/');
                    },
                    child: Container(
                      height: compact ? 58 : 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(34)),
                      child: Text(s.startListening, style: blockText(20, color: c.bg)),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child:
                      Center(child: Text(s.noSignUp, style: context.text.bodySmall?.copyWith(color: c.textTertiary))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 一个话题色块：没选是大圆角，选中弹成小圆角并打勾。引导页和「感兴趣的话题」页共用。
class TopicBlock extends StatelessWidget {
  const TopicBlock({super.key, required this.label, required this.tone, required this.selected, required this.onTap});
  final String label;
  final BlockTone tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: LayoutBuilder(builder: (context, box) {
          final round = (box.maxHeight / 2).clamp(0.0, 52.0);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutBack,
            decoration: BoxDecoration(
              color: tone.of(context),
              borderRadius: BorderRadius.circular(selected ? 16 : round),
            ),
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, maxLines: 1, style: blockText(25, color: tone.on)),
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: const Duration(milliseconds: 350),
                    curve: selected ? Curves.easeOutBack : Curves.easeIn,
                    child: Icon(Icons.check_rounded, size: 26, color: tone.on),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
