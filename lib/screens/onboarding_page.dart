import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/sample_data.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import '../widgets/app_mark.dart';
import '../widgets/common.dart';
import '../widgets/cover.dart';

/// 引导页：免登录，选几个话题后直接进入首页。没有「跳过」和登录入口。
class OnboardingPage extends ConsumerWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final selected = ref.watch(settingsProvider.select((x) => x.topics));
    final c = context.colors;
    // 整页不滚动：按钮固定在底部，话题和文案紧贴在按钮上方，
    // 顶部的封面插画占剩下的高度、放不下就按比例缩小，矮屏上太小就不显示。
    // 字号上限 1.3 倍，避免系统大字号把话题挤出屏幕。
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                const _Logo(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => box.maxHeight < 120
                        ? const SizedBox.shrink()
                        : Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(width: box.maxWidth, height: 276, child: const _Hero()),
                            ),
                          ),
                  ),
                ),
                Text(s.onboardingTitle, style: context.text.displaySmall),
                const SizedBox(height: 10),
                Text(s.onboardingBody, style: context.text.bodyLarge?.copyWith(color: c.textSecondary)),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < s.topics.length; i++)
                      TopicChip(
                        label: s.topics[i],
                        selected: selected.contains(i),
                        onTap: () => ref.read(settingsProvider.notifier).toggleTopic(i),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                PillButton(
                  label: s.startListening,
                  height: 56,
                  expand: true,
                  onTap: () {
                    ref.read(settingsProvider.notifier).completeOnboarding();
                    context.go('/');
                  },
                ),
                SizedBox(
                  height: 44,
                  child: Center(
                    child: Text(s.noSignUp, style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 顶部三张叠放的装饰封面（只用示例节目的配色，不显示名字；设计尺寸 276 高，外面按可用高度缩放）。
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 56,
          child: Transform.rotate(
            angle: -0.14,
            child: Cover(show: sampleShows[2], size: 150, radius: 24, shadow: true),
          ),
        ),
        Positioned(
          right: 0,
          top: 34,
          child: Transform.rotate(
            angle: 0.12,
            child: Cover(show: sampleShows[1], size: 140, radius: 24, shadow: true),
          ),
        ),
        Align(
          alignment: const Alignment(0, 0.85),
          child: Cover(show: sampleShows[0], size: 168, radius: 28, shadow: true),
        ),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppMark(size: 32, radius: 10),
        const SizedBox(width: 10),
        Text(AppLocalizations.of(context).appName,
            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class TopicChip extends StatelessWidget {
  const TopicChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.state,
          curve: Motion.curve,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: selected ? c.textPrimary : c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? c.textPrimary : c.divider),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 16, color: c.bg),
                const SizedBox(width: 4),
              ],
              Text(label,
                  style: context.text.bodyMedium?.copyWith(
                    color: selected ? c.bg : c.textSecondary,
                    fontWeight: FontWeight.w600,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
