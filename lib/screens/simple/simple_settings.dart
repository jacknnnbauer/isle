import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../platform.dart';
import '../../state/settings.dart';
import '../../sync/sync_service.dart';
import '../../theme/tokens.dart';
import '../../widgets/account_sheet.dart';
import '../help_page.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/common.dart';
import '../../widgets/recap_card.dart';
import '../../widgets/scroll_hide_dock.dart';

/// 简洁模式设置：顶部「简洁 | 丰富」切换，其余为点击即切换数值的纯列表。
class SimpleSettingsPage extends ConsumerWidget {
  const SimpleSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final st = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final themeIndex = [ThemeMode.light, ThemeMode.dark, ThemeMode.system].indexOf(st.themeMode);

    final rows = <(String, String, VoidCallback)>[
      (
        s.language,
        st.locale.languageCode == 'en' ? 'English' : '简体中文',
        () => ctrl.setLocale(Locale(st.locale.languageCode == 'en' ? 'zh' : 'en'))
      ),
      (
        s.theme,
        s.themes[themeIndex],
        () => ctrl.setThemeMode([ThemeMode.light, ThemeMode.dark, ThemeMode.system][(themeIndex + 1) % 3])
      ),
      if (isDesktop)
        (
          s.desktopLayout,
          [s.layoutColumns, s.layoutTopBar, s.layoutBoard][st.desktopLayout.index],
          () => ctrl.setDesktopLayout(DesktopLayout.values[(st.desktopLayout.index + 1) % 3])
        ),
      (s.defaultSpeed, speedLabel(st.defaultSpeed), ctrl.cycleDefaultSpeed),
      (s.autoplay, st.autoplay ? s.on : s.off, () => ctrl.setAutoplay(!st.autoplay)),
      (s.autoDownloadShort, st.autoDownload ? s.wifiOnly : s.offLong, () => ctrl.setAutoDownload(!st.autoDownload)),
    ];
    // 简洁模式不出现 Pro 推广入口。
    final sync = ref.watch(syncProvider);
    final links = <(String, VoidCallback)>[
      if (sync.account == null)
        (s.signInToSync, () => showSignInSheet(context, ref))
      else
        ('${s.signOut} · ${sync.account!.label ?? s.signedIn}', () => signOut(context, ref)),
      (s.opml, () => showFeedSheet(context, ref, includeAdd: false)),
      (s.help, () => context.push('/me/help')),
      ('${s.version} $appVersion', () => context.push('/me/help')),
    ];

    return ColoredBox(
      color: c.bgSimple,
      child: ScrollHideDock(
        child: ListView(
          padding: EdgeInsets.fromLTRB(Space.pageSimple, top + 12, Space.pageSimple, 120),
          children: [
            Text(s.settings, style: context.text.headlineMedium),
            const SizedBox(height: 20),
            const RecapCard(),
            const SizedBox(height: 20),
            Text(s.layoutMode,
                style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.divider),
              ),
              child: Row(
                children: [
                  for (final (i, label) in [s.simpleShort, s.richShort].indexed)
                    Expanded(
                      child: Clickable(
                        onTap: () => ctrl.setUiMode(i == 0 ? UiMode.simple : UiMode.rich),
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          color: (i == 0) == st.isSimple ? c.textPrimary : Colors.transparent,
                          child: Text(label,
                              style: context.text.bodyMedium?.copyWith(
                                fontWeight: (i == 0) == st.isSimple ? FontWeight.w700 : FontWeight.w500,
                                color: (i == 0) == st.isSimple ? c.bg : c.textSecondary,
                              )),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            for (final r in rows)
              Clickable(
                // 点一下切换：轻震 + 数值跳动。
                onTap: withTick(r.$3),
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(140)))),
                  child: Row(
                    children: [
                      Expanded(child: Text(r.$1, style: context.text.bodyLarge)),
                      BumpText(r.$2, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: Space.section),
            for (final l in links)
              Clickable(
                onTap: l.$2,
                child: Container(
                  height: 56,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider.withAlpha(140)))),
                  child: Text(l.$1, style: context.text.bodyLarge),
                ),
              ),
            const SizedBox(height: Space.xxl),
            Text(s.tapToCycle,
                style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}
