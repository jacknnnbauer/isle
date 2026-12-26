import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../platform.dart';
import '../../state/settings.dart';
import '../../sync/sync_service.dart';
import '../../theme/block.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_mark.dart';
import '../../widgets/account_sheet.dart';
import '../../widgets/avatar.dart';
import '../../widgets/block_shapes.dart';
import '../../widgets/common.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/recap_card.dart';
import '../../widgets/scroll_hide_dock.dart';
import '../help_page.dart';

/// 「色块」外观的「我的」：账号、收听回顾、界面、播放、通用各占一块。设置项和 [RichMePage] 相同。
class BlockMePage extends ConsumerWidget {
  const BlockMePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final st = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    const themes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];
    const onLime = _RowColors(kInk, kInk);
    final onSoft = _RowColors(c.textPrimary, c.textTertiary);

    return ScrollHideDock(
      child: ListView(
        padding: EdgeInsets.fromLTRB(12, top + 12, 12, 120),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(s.me, style: blockText(40, color: c.textPrimary)),
          ),
          const SizedBox(height: 16),
          _Profile(isPro: st.isPro),
          const SizedBox(height: 8),
          const RecapCard(),
          _Title(s.layoutMode),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ModeBlock(
                    title: s.rich,
                    subtitle: s.richSub,
                    selected: !st.isSimple,
                    onTap: () => ctrl.setUiMode(UiMode.rich),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ModeBlock(
                    title: s.simple,
                    subtitle: s.simpleSub,
                    selected: st.isSimple,
                    onTap: () => ctrl.setUiMode(UiMode.simple),
                  ),
                ),
              ],
            ),
          ),
          if (isDesktop)
            _Choice(
              label: s.desktopLayout,
              options: [s.layoutColumns, s.layoutTopBar, s.layoutBoard],
              index: st.desktopLayout.index,
              onChanged: (i) => ctrl.setDesktopLayout(DesktopLayout.values[i]),
            ),
          _Choice(
            label: s.lookStyle,
            options: [s.lookBlock, s.lookClassic],
            index: st.look.index,
            onChanged: (i) => ctrl.setLook(AppLook.values[i]),
          ),
          _Choice(
            label: s.theme,
            options: s.themes,
            index: themes.indexOf(st.themeMode),
            onChanged: (i) => ctrl.setThemeMode(themes[i]),
          ),
          _Choice(
            label: s.language,
            options: const ['简体中文', 'English'],
            index: st.locale.languageCode == 'en' ? 1 : 0,
            onChanged: (i) => ctrl.setLocale(Locale(i == 1 ? 'en' : 'zh')),
          ),
          _Title(s.playback),
          _Panel(
            color: BlockTone.lime.of(context),
            children: [
              _Row(
                  label: s.defaultSpeed,
                  value: speedLabel(st.defaultSpeed),
                  colors: onLime,
                  onTap: ctrl.cycleDefaultSpeed),
              for (final (label, value, set) in [
                (s.autoplay, st.autoplay, ctrl.setAutoplay),
                (s.newEpisodeAlerts, st.newEpisodeAlerts, ctrl.setNewEpisodeAlerts),
                (s.trimSilence, st.trimSilence, ctrl.setTrimSilence),
              ])
                _Row(
                  label: label,
                  colors: onLime,
                  trailing: AppSwitch(value: value, onChanged: set, label: label, onTone: true),
                ),
            ],
          ),
          _Title(s.general),
          _Panel(
            color: c.surface,
            children: [
              _Row(
                label: s.interestTopics,
                value: s.topicsChosen(st.topics.length),
                colors: onSoft,
                onTap: () => context.push('/me/topics'),
              ),
              _Row(
                label: s.autoDownloadShort,
                value: st.autoDownload ? s.wifiOnly : s.offLong,
                colors: onSoft,
                onTap: () => ctrl.setAutoDownload(!st.autoDownload),
              ),
              _Row(label: s.opml, colors: onSoft, onTap: () => showFeedSheet(context, ref, includeAdd: false)),
              _Row(label: s.help, colors: onSoft, onTap: () => context.push('/me/help')),
              // 版本号：点了也进帮助页（那里有常见问题和版本信息）。
              _Row(
                label: s.version,
                colors: onSoft,
                trailing: Text(appVersion, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                onTap: () => context.push('/me/help'),
              ),
            ],
          ),
          // 开发用：切换会员状态以查看 PRO 角标；只在 debug 包里出现。
          if (kDebugMode)
            Center(
              child: TextButton(
                onPressed: () => ctrl.setPro(!st.isPro),
                child: Text('Debug · Pro: ${st.isPro}', style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 账号：整块点了，未登录弹登录面板，已登录弹账号操作。
class _Profile extends ConsumerWidget {
  const _Profile({required this.isPro});
  final bool isPro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final sync = ref.watch(syncProvider);
    final account = sync.account;
    final failed = sync.status == SyncStatus.failed;
    const tone = BlockTone.sky;
    final initial = account == null ? null : Avatar.initialOf(account.label);
    return Semantics(
      button: true,
      child: Clickable(
        onTap: () => onAccountTap(context, ref),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: tone.of(context), borderRadius: BorderRadius.circular(Radii.dock)),
          child: Row(
            children: [
              if (initial == null)
                const AppMark(size: 58)
              else
                Flower(
                  size: 58,
                  petals: 8,
                  depth: 0.09,
                  color: kInk,
                  child: Text(initial, style: blockText(25, color: Colors.white)),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(account == null ? s.guest : (account.label ?? s.signedIn),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: blockText(20, color: tone.on)),
                        ),
                        // PRO 角标：只在会员时渲染；非会员不留占位。
                        if (isPro)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(6)),
                            child: Text('PRO',
                                style: context.text.labelSmall
                                    ?.copyWith(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // 同步失败时点副标题重试。
                    Clickable(
                      onTap: failed ? () => ref.read(syncProvider.notifier).syncNow() : null,
                      child: Text(isPro ? s.proUntil : syncStatusText(s, sync),
                          style: context.text.bodySmall?.copyWith(
                            color: tone.onSoft,
                            fontWeight: failed ? FontWeight.w800 : FontWeight.w600,
                            height: 1.35,
                          )),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                child: Clickable(
                  onTap: () => account == null ? showSignInSheet(context, ref) : signOut(context, ref),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: Space.minTap),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(22)),
                    child: Text(account == null ? s.signInSync : s.signOut,
                        style: context.text.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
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

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 28, 8, 12),
        child: Text(text, style: blockText(22, color: context.colors.textPrimary)),
      );
}

/// 丰富 / 简洁：正在用的那块是淡紫色，角上有勾。
class _ModeBlock extends StatelessWidget {
  const _ModeBlock({required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const tone = BlockTone.lilac;
    return Semantics(
      button: true,
      selected: selected,
      child: Clickable(
        onTap: withTick(onTap),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? tone.of(context) : c.surface,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(title, style: blockText(20, color: selected ? tone.on : c.textPrimary)),
                    ),
                  ),
                  if (selected) const Icon(Icons.check_rounded, size: 24, color: kInk),
                ],
              ),
              const SizedBox(height: 6),
              Text(subtitle,
                  style: context.text.bodySmall
                      ?.copyWith(color: selected ? tone.onSoft : c.textTertiary, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一行小标题 + 一排胶囊。
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.options, required this.index, required this.onChanged});
  final String label;
  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    context.text.bodySmall?.copyWith(color: context.colors.textTertiary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Segmented(labels: options, index: index, onChanged: onChanged),
          ],
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.color, required this.children});
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.dock)),
        child: Column(children: children),
      );
}

class _RowColors {
  const _RowColors(this.label, this.value);
  final Color label;
  final Color value;
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.colors, this.value, this.trailing, this.onTap});
  final String label;
  final _RowColors colors;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    return Clickable(
      // 带数值的行点了直接切换：轻震 + 数值跳动。
      onTap: value != null && tap != null ? withTick(tap) : tap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: context.text.bodyMedium?.copyWith(color: colors.label, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            if (value != null)
              BumpText(value!,
                  style: context.text.bodyMedium?.copyWith(color: colors.value, fontWeight: FontWeight.w700)),
            if (trailing != null)
              trailing!
            else if (value == null)
              Icon(Icons.chevron_right_rounded, color: colors.value),
          ],
        ),
      ),
    );
  }
}
