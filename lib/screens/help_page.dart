import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../theme/tokens.dart';
import 'discover_pages.dart';

/// 版本号：和 pubspec.yaml 的 version 保持一致，发版时一起改。
const appVersion = '0.4.1';

/// 帮助与反馈：常见问题（点了展开答案）+ 版本号。
class HelpPage extends ConsumerWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final faqs = [
      (s.faq1q, s.faq1a),
      (s.faq2q, s.faq2a),
      (s.faq3q, s.faq3a),
      (s.faq4q, s.faq4a),
      (s.faq5q, s.faq5a),
    ];
    return SubPage(
      title: s.help,
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: Space.page),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.card)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, (q, a)) in faqs.indexed) ...[
                if (i > 0) Divider(height: 1, indent: Space.l, endIndent: Space.l, color: c.divider),
                Theme(
                  // 去掉 ExpansionTile 展开时默认的上下分隔线。
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: Space.l),
                    childrenPadding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
                    expandedAlignment: Alignment.centerLeft,
                    iconColor: c.textTertiary,
                    collapsedIconColor: c.textTertiary,
                    title: Text(q, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    children: [
                      Text(a, style: context.text.bodyMedium?.copyWith(color: c.textSecondary, height: 1.6)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: Space.xxl),
          child: Center(
            child: Text('${s.appName} · ${s.appVersion(appVersion)}',
                style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
          ),
        ),
      ],
    );
  }
}
