import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../platform.dart';
import '../../state/settings.dart';
import '../../sync/sync_service.dart';
import '../../theme/tokens.dart';
import '../../widgets/account_sheet.dart';
import '../help_page.dart';
import '../../widgets/avatar.dart';
import '../../widgets/common.dart';
import '../../widgets/recap_card.dart';
import '../../widgets/feed_actions.dart';
import '../../widgets/scroll_hide_dock.dart';

/// 丰富模式「我的」：账户、界面模式、语言、主题、播放偏好、通用。
class RichMePage extends ConsumerWidget {
  const RichMePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final st = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final themeIndex = switch (st.themeMode) {
      ThemeMode.light => 0,
      ThemeMode.dark => 1,
      ThemeMode.system => 2,
    };

    return ScrollHideDock(
      child: ListView(
        padding: EdgeInsets.fromLTRB(Space.page, top + 12, Space.page, 120),
        children: [
          Text(s.me, style: context.text.headlineLarge),
          const SizedBox(height: 16),
          _ProfileCard(isPro: st.isPro),
          const SizedBox(height: 12),
          const RecapCard(),
          _Label(s.layoutMode),
          // 两张卡片等高：英文副标题行数不同，不拉齐会一高一低。
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ModeCard(
                    title: s.rich,
                    subtitle: s.richSub,
                    preview: const _RichThumb(),
                    selected: !st.isSimple,
                    onTap: () => ctrl.setUiMode(UiMode.rich),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeCard(
                    title: s.simple,
                    subtitle: s.simpleSub,
                    preview: const _SimpleThumb(),
                    selected: st.isSimple,
                    onTap: () => ctrl.setUiMode(UiMode.simple),
                  ),
                ),
              ],
            ),
          ),
          if (isDesktop) ...[
            _Label(s.desktopLayout),
            Segmented(
              labels: [s.layoutColumns, s.layoutTopBar, s.layoutBoard],
              index: st.desktopLayout.index,
              onChanged: (i) => ctrl.setDesktopLayout(DesktopLayout.values[i]),
            ),
          ],
          _Label(s.lookStyle),
          Segmented(
            labels: [s.lookBlock, s.lookClassic],
            index: st.look == AppLook.block ? 0 : 1,
            onChanged: (i) => ctrl.setLook(AppLook.values[i]),
          ),
          _Label(s.language),
          Segmented(
            labels: const ['简体中文', 'English'],
            index: st.locale.languageCode == 'en' ? 1 : 0,
            onChanged: (i) => ctrl.setLocale(Locale(i == 1 ? 'en' : 'zh')),
          ),
          _Label(s.theme),
          Segmented(
            labels: s.themes,
            index: themeIndex,
            onChanged: (i) => ctrl.setThemeMode([ThemeMode.light, ThemeMode.dark, ThemeMode.system][i]),
          ),
          _Label(s.playback),
          _Group(children: [
            _Row(label: s.defaultSpeed, value: speedLabel(st.defaultSpeed), onTap: ctrl.cycleDefaultSpeed),
            _Row(
                label: s.autoplay,
                trailing: AppSwitch(value: st.autoplay, onChanged: ctrl.setAutoplay, label: s.autoplay)),
            _Row(
              label: s.newEpisodeAlerts,
              trailing:
                  AppSwitch(value: st.newEpisodeAlerts, onChanged: ctrl.setNewEpisodeAlerts, label: s.newEpisodeAlerts),
            ),
            _Row(
                label: s.trimSilence,
                trailing: AppSwitch(value: st.trimSilence, onChanged: ctrl.setTrimSilence, label: s.trimSilence)),
          ]),
          _Label(s.general),
          _Group(children: [
            _Row(
              label: s.interestTopics,
              value: s.topicsChosen(st.topics.length),
              onTap: () => context.push('/me/topics'),
            ),
            _Row(
              label: s.autoDownloadShort,
              value: st.autoDownload ? s.wifiOnly : s.offLong,
              onTap: () => ctrl.setAutoDownload(!st.autoDownload),
            ),
            _Row(label: s.opml, onTap: () => showFeedSheet(context, ref, includeAdd: false)),
            _Row(label: s.help, onTap: () => context.push('/me/help')),
            // 版本号：点了也进帮助页（那里有常见问题和版本信息）。
            _Row(
              label: s.version,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(appVersion, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
                Icon(Icons.chevron_right_rounded, color: c.textTertiary),
              ]),
              onTap: () => context.push('/me/help'),
            ),
          ]),
          // 开发用：切换会员状态以查看 PRO 角标；只在 debug 包里出现。
          if (kDebugMode) ...[
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: () => ctrl.setPro(!st.isPro),
                child: Text('Debug · Pro: ${st.isPro}', style: context.text.bodySmall?.copyWith(color: c.textTertiary)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.isPro});
  final bool isPro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final sync = ref.watch(syncProvider);
    final account = sync.account;
    // 副标题：会员显示到期日；否则已登录显示同步状态，未登录显示「保存在本机」。
    final subtitle = isPro ? s.proUntil : syncStatusText(s, sync);
    // 整张卡片点了：未登录弹登录面板，已登录弹账号操作（同「登录同步」按钮）。
    return Clickable(
      onTap: () => onAccountTap(context, ref),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.card)),
        child: Row(
          children: [
            Avatar(uid: account?.uid, name: account?.label),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          account == null ? s.guest : (account.label ?? s.signedIn),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      // PRO 角标：只在会员时渲染，贴在名字右上角；非会员不留占位。
                      if (isPro)
                        Transform.translate(
                          offset: const Offset(3, -4),
                          child: Container(
                            height: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(5)),
                            child: Text('PRO',
                                style: TextStyle(
                                    color: c.bg, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // 同步失败时点副标题重试。
                  Clickable(
                    onTap: sync.status == SyncStatus.failed ? () => ref.read(syncProvider.notifier).syncNow() : null,
                    child: Text(subtitle,
                        style: context.text.bodySmall?.copyWith(
                          color: sync.status == SyncStatus.failed ? c.danger : c.textTertiary,
                          fontWeight: FontWeight.w400,
                        )),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => account == null ? showSignInSheet(context, ref) : signOut(context, ref),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                backgroundColor: c.segmentTrack,
                foregroundColor: account == null ? c.textPrimary : c.danger,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(account == null ? s.signInSync : s.signOut,
                  style: context.text.labelLarge?.copyWith(color: account == null ? c.textPrimary : c.danger)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.preview,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final Widget preview;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: Clickable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.state,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.cover),
            border: Border.all(color: selected ? c.accent : c.divider, width: selected ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              preview,
              const SizedBox(height: 10),
              Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: context.text.bodySmall?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w400)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Text(text,
          style: context.text.bodySmall?.copyWith(color: context.colors.textTertiary, fontWeight: FontWeight.w700)),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: context.colors.surface, borderRadius: BorderRadius.circular(Radii.cover)),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i < children.length - 1
                    ? Border(bottom: BorderSide(color: context.colors.divider.withAlpha(150)))
                    : null,
              ),
              child: children[i],
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.value, this.trailing, this.onTap});
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // 带数值的行（倍速、自动下载）点了直接切换：轻震 + 数值跳动。
    final tap = onTap;
    return Clickable(
      onTap: value != null && tap != null ? withTick(tap) : tap,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w500))),
            if (value != null) BumpText(value!, style: context.text.bodyMedium?.copyWith(color: c.textTertiary)),
            if (trailing != null) trailing! else Icon(Icons.chevron_right_rounded, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// 模式卡片里的缩略预览（92 高）：示意两种模式的首页结构，不是真实截图。
class _ThumbFrame extends StatelessWidget {
  const _ThumbFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 92,
      padding: const EdgeInsets.all(Space.s),
      decoration: BoxDecoration(color: context.colors.bg, borderRadius: BorderRadius.circular(Radii.small)),
      child: child,
    );
  }
}

class _RichThumb extends StatelessWidget {
  const _RichThumb();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bar(double w, Color color) =>
        Container(width: w, height: 6, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)));
    return _ThumbFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            bar(16, c.textPrimary),
            const SizedBox(width: 3),
            bar(16, c.switchOff),
            const SizedBox(width: 3),
            bar(16, c.switchOff)
          ]),
          const SizedBox(height: 6),
          Container(height: 18, decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(5))),
          const SizedBox(height: 6),
          // 窄屏（360 宽）上缩略图只有 115 宽：方块最大 26，放不下就按宽度均分缩小。
          Row(
            children: [
              for (final (i, color)
                  in const [Color(0xFF22303C), Color(0xFFE7DDCF), Color(0xFF3E5C4B), Color(0xFF5B4B8A)].indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 26),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child:
                          DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const Spacer(),
          Container(
              height: 8,
              decoration: BoxDecoration(color: const Color(0xFFEFEAE2), borderRadius: BorderRadius.circular(4))),
        ],
      ),
    );
  }
}

class _SimpleThumb extends StatelessWidget {
  const _SimpleThumb();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _ThumbFrame(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                  width: 28,
                  height: 6,
                  decoration: BoxDecoration(color: c.textPrimary, borderRadius: BorderRadius.circular(3))),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.textPrimary, width: 1.5)),
              ),
            ],
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: c.switchOff, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 4),
                Container(
                  width: 56,
                  height: 12,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: c.divider),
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
