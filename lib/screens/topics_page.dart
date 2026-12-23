import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../theme/tokens.dart';
import 'block/block_onboarding.dart';
import 'discover_pages.dart';
import 'onboarding_page.dart';

/// 「我的 → 感兴趣的话题」：改引导页选过的话题，点了就生效，「为你推荐」跟着换。
class TopicsPage extends ConsumerWidget {
  const TopicsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final selected = ref.watch(settingsProvider.select((x) => x.topics));
    final c = context.colors;
    void toggle(int i) => ref.read(settingsProvider.notifier).toggleTopic(i);
    Widget tile(int i) => Expanded(
          child: SizedBox(
            height: 96,
            child: TopicBlock(
              label: s.topics[i],
              tone: BlockOnboardingPage.tones[i],
              selected: selected.contains(i),
              onTap: () => toggle(i),
            ),
          ),
        );
    return SubPage(
      title: s.interestTopics,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.page),
          child: Text(s.interestTopicsBody, style: context.text.bodyMedium?.copyWith(color: c.textSecondary)),
        ),
        const SizedBox(height: 20),
        if (c.block)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(children: [
              for (var i = 0; i < s.topics.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(children: [tile(i), const SizedBox(width: 8), tile(i + 1)]),
              ],
            ]),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.page),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < s.topics.length; i++)
                TopicChip(label: s.topics[i], selected: selected.contains(i), onTap: () => toggle(i)),
            ]),
          ),
      ],
    );
  }
}
