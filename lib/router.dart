import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/block/block_episode.dart';
import 'screens/block/block_home.dart';
import 'screens/block/block_me.dart';
import 'screens/block/block_onboarding.dart';
import 'screens/block/block_player.dart';
import 'screens/block/block_show.dart';
import 'screens/desktop/desktop_board.dart';
import 'screens/desktop/desktop_player.dart';
import 'screens/discover_pages.dart';
import 'screens/episode_page.dart';
import 'screens/help_page.dart';
import 'screens/onboarding_page.dart';
import 'screens/rich/rich_home.dart';
import 'screens/rich/rich_library.dart';
import 'screens/recap_page.dart';
import 'screens/rich/rich_me.dart';
import 'screens/rich/rich_player.dart';
import 'screens/rich/rich_search.dart';
import 'screens/rich/rich_show.dart';
import 'screens/simple/simple_home.dart';
import 'screens/simple/simple_library.dart';
import 'screens/simple/simple_player.dart';
import 'screens/simple/simple_search.dart';
import 'screens/simple/simple_settings.dart';
import 'screens/simple/simple_show.dart';
import 'platform.dart';
import 'state/settings.dart';
import 'screens/topics_page.dart';
import 'theme/tokens.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/desktop_frame.dart';
import 'widgets/motion.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// 电脑版从左栏、右栏直接换到另一档节目或单集时，路由看来还是同一页，过渡动画在这里补上。
Widget _swap(Widget page) => !isDesktop
    ? page
    : AnimatedSwitcher(
        duration: const Duration(milliseconds: 340),
        reverseDuration: const Duration(milliseconds: 160),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
        transitionBuilder: (child, animation) => RiseIn(animation: animation, child: child),
        child: page,
      );

Widget _episode(GoRouterState state) {
  final id = state.pathParameters['id']!;
  final page = EpisodePage(episodeId: id);
  return _swap(PageWidth(
    key: ValueKey('episode-$id'),
    child: ModeSwitch(rich: page, block: BlockEpisodePage(episodeId: id), simple: page),
  ));
}

Widget _show(GoRouterState state) {
  final id = state.pathParameters['id']!;
  // 电脑版能从左栏直接换到另一档节目：带上 id，筛选、滚动位置不会留给下一档。
  return _swap(PageWidth(
    key: ValueKey('show-$id'),
    child: ModeSwitch(
        rich: RichShowPage(showId: id), block: BlockShowPage(showId: id), simple: SimpleShowPage(showId: id)),
  ));
}

/// 首页。电脑版「一屏」布局换成色块面板。
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isDesktop && ref.watch(settingsProvider.select((s) => s.desktopLayout == DesktopLayout.board))) {
      return const DesktopBoard();
    }
    return const PageWidth(
      max: 1240,
      child: ModeSwitch(rich: RichHomePage(), block: BlockHomePage(), simple: SimpleHomePage()),
    );
  }
}

/// 路由：三个 Tab（首页 / 资料库 / 我的）+ 搜索、节目详情、全屏播放页。
/// 只在首次启动（引导未完成）时进入 /onboarding。用 read：路由只建一次，设置变化不重建。
final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: ref.read(settingsProvider).onboarded ? '/' : '/onboarding',
      routes: [
        GoRoute(
            path: '/onboarding',
            builder: (_, __) => const PageWidth(
                max: 520,
                child: ModeSwitch(rich: OnboardingPage(), block: BlockOnboardingPage(), simple: OnboardingPage()))),
        GoRoute(
          path: '/search',
          parentNavigatorKey: rootNavigatorKey,
          builder: (_, __) => const PageWidth(child: ModeSwitch(rich: RichSearchPage(), simple: SimpleSearchPage())),
          // 从搜索打开的节目叠在搜索页上，返回回到搜索结果。
          routes: [
            GoRoute(path: 'show/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, state) => _show(state)),
            GoRoute(path: 'episode/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, state) => _episode(state)),
          ],
        ),
        GoRoute(
          path: '/player',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            fullscreenDialog: true,
            // 电脑版的展开动画由外框来画（从播放条长到整个窗口），这里只在动画结束后接手，时间比它长一点。
            transitionDuration: isDesktop ? const Duration(milliseconds: 700) : Motion.player,
            reverseTransitionDuration: isDesktop ? const Duration(milliseconds: 200) : Motion.player,
            child: isDesktop
                ? const DesktopPlayerSlot()
                : const ModeSwitch(rich: RichPlayerPage(), block: BlockPlayerPage(), simple: SimplePlayerPage()),
            transitionsBuilder: (context, animation, secondary, child) => isDesktop
                ? child
                : SlideTransition(
                    position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                        .animate(CurvedAnimation(parent: animation, curve: Motion.curve)),
                    child: child,
                  ),
          ),
          // 从播放页点标题 / 节目名打开的页面叠在播放页上，返回回到播放页。
          routes: [
            GoRoute(path: 'show/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, state) => _show(state)),
            GoRoute(path: 'episode/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, state) => _episode(state)),
          ],
        ),
        // 收听回顾：全屏，从「我的」的回顾卡连点三下打开；淡入 + 轻微放大。
        GoRoute(
          path: '/recap',
          parentNavigatorKey: rootNavigatorKey,
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            fullscreenDialog: true,
            transitionDuration: const Duration(milliseconds: 420),
            reverseTransitionDuration: isDesktop ? const Duration(milliseconds: 90) : Motion.player,
            child: const PageWidth(max: 520, child: RecapPage()),
            transitionsBuilder: (context, animation, secondary, child) {
              // 电脑版外框会把前后两个画面淡入淡出，这里不再叠一层。
              if (isDesktop) return child;
              final a = CurvedAnimation(parent: animation, curve: Motion.curve);
              return FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
              );
            },
          ),
        ),
        StatefulShellRoute(
          builder: (context, state, shell) => AppShell(shell: shell),
          navigatorContainerBuilder: (context, shell, children) => isDesktop
              ? DesktopTabs(shell: shell, children: children)
              : IndexedStack(
                  index: shell.currentIndex,
                  children: [
                    for (final (i, child) in children.indexed)
                      Offstage(
                        offstage: i != shell.currentIndex,
                        child: TickerMode(enabled: i == shell.currentIndex, child: child),
                      ),
                  ],
                ),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/',
                builder: (_, __) => const _Home(),
                routes: [
                  GoRoute(path: 'show/:id', builder: (_, state) => _show(state)),
                  GoRoute(path: 'episode/:id', builder: (_, state) => _episode(state)),
                  GoRoute(path: 'foryou', builder: (_, __) => const PageWidth(child: ForYouPage())),
                  GoRoute(path: 'charts', builder: (_, __) => const PageWidth(child: ChartsPage())),
                  GoRoute(path: 'collection', builder: (_, __) => const PageWidth(child: CollectionPage())),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/library',
                builder: (_, __) =>
                    const PageWidth(max: 1240, child: ModeSwitch(rich: RichLibraryPage(), simple: SimpleLibraryPage())),
                routes: [
                  GoRoute(path: 'show/:id', builder: (_, state) => _show(state)),
                  GoRoute(path: 'episode/:id', builder: (_, state) => _episode(state)),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/me',
                builder: (_, __) => const PageWidth(
                    max: 760,
                    child: ModeSwitch(rich: RichMePage(), block: BlockMePage(), simple: SimpleSettingsPage())),
                routes: [
                  GoRoute(path: 'help', builder: (_, __) => const PageWidth(child: HelpPage())),
                  GoRoute(path: 'topics', builder: (_, __) => const PageWidth(child: TopicsPage())),
                ],
              ),
            ]),
          ],
        ),
      ],
    ));
