import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/block/block_episode.dart';
import 'screens/block/block_home.dart';
import 'screens/block/block_me.dart';
import 'screens/block/block_onboarding.dart';
import 'screens/block/block_player.dart';
import 'screens/block/block_show.dart';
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
import 'state/settings.dart';
import 'screens/topics_page.dart';
import 'theme/tokens.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';

final _rootKey = GlobalKey<NavigatorState>();

Widget _episode(GoRouterState state) {
  final id = state.pathParameters['id']!;
  final page = EpisodePage(episodeId: id);
  return ModeSwitch(rich: page, block: BlockEpisodePage(episodeId: id), simple: page);
}

Widget _show(GoRouterState state) {
  final id = state.pathParameters['id']!;
  return ModeSwitch(
      rich: RichShowPage(showId: id), block: BlockShowPage(showId: id), simple: SimpleShowPage(showId: id));
}

/// 路由：三个 Tab（首页 / 资料库 / 我的）+ 搜索、节目详情、全屏播放页。
/// 只在首次启动（引导未完成）时进入 /onboarding。用 read：路由只建一次，设置变化不重建。
final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      navigatorKey: _rootKey,
      initialLocation: ref.read(settingsProvider).onboarded ? '/' : '/onboarding',
      routes: [
        GoRoute(
            path: '/onboarding',
            builder: (_, __) =>
                const ModeSwitch(rich: OnboardingPage(), block: BlockOnboardingPage(), simple: OnboardingPage())),
        GoRoute(
          path: '/search',
          parentNavigatorKey: _rootKey,
          builder: (_, __) => const ModeSwitch(rich: RichSearchPage(), simple: SimpleSearchPage()),
          // 从搜索打开的节目叠在搜索页上，返回回到搜索结果。
          routes: [
            GoRoute(path: 'show/:id', parentNavigatorKey: _rootKey, builder: (_, state) => _show(state)),
            GoRoute(path: 'episode/:id', parentNavigatorKey: _rootKey, builder: (_, state) => _episode(state)),
          ],
        ),
        GoRoute(
          path: '/player',
          parentNavigatorKey: _rootKey,
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            fullscreenDialog: true,
            transitionDuration: Motion.player,
            reverseTransitionDuration: Motion.player,
            child: const ModeSwitch(rich: RichPlayerPage(), block: BlockPlayerPage(), simple: SimplePlayerPage()),
            transitionsBuilder: (context, animation, secondary, child) => SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                  .animate(CurvedAnimation(parent: animation, curve: Motion.curve)),
              child: child,
            ),
          ),
          // 从播放页点标题 / 节目名打开的页面叠在播放页上，返回回到播放页。
          routes: [
            GoRoute(path: 'show/:id', parentNavigatorKey: _rootKey, builder: (_, state) => _show(state)),
            GoRoute(path: 'episode/:id', parentNavigatorKey: _rootKey, builder: (_, state) => _episode(state)),
          ],
        ),
        // 收听回顾：全屏，从「我的」的回顾卡连点三下打开；淡入 + 轻微放大。
        GoRoute(
          path: '/recap',
          parentNavigatorKey: _rootKey,
          pageBuilder: (context, state) => CustomTransitionPage(
            key: state.pageKey,
            fullscreenDialog: true,
            transitionDuration: const Duration(milliseconds: 420),
            reverseTransitionDuration: Motion.player,
            child: const RecapPage(),
            transitionsBuilder: (context, animation, secondary, child) {
              final a = CurvedAnimation(parent: animation, curve: Motion.curve);
              return FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
              );
            },
          ),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/',
                builder: (_, __) =>
                    const ModeSwitch(rich: RichHomePage(), block: BlockHomePage(), simple: SimpleHomePage()),
                routes: [
                  GoRoute(path: 'show/:id', builder: (_, state) => _show(state)),
                  GoRoute(path: 'episode/:id', builder: (_, state) => _episode(state)),
                  GoRoute(path: 'foryou', builder: (_, __) => const ForYouPage()),
                  GoRoute(path: 'charts', builder: (_, __) => const ChartsPage()),
                  GoRoute(path: 'collection', builder: (_, __) => const CollectionPage()),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/library',
                builder: (_, __) => const ModeSwitch(rich: RichLibraryPage(), simple: SimpleLibraryPage()),
                routes: [
                  GoRoute(path: 'show/:id', builder: (_, state) => _show(state)),
                  GoRoute(path: 'episode/:id', builder: (_, state) => _episode(state)),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/me',
                builder: (_, __) =>
                    const ModeSwitch(rich: RichMePage(), block: BlockMePage(), simple: SimpleSettingsPage()),
                routes: [
                  GoRoute(path: 'help', builder: (_, __) => const HelpPage()),
                  GoRoute(path: 'topics', builder: (_, __) => const TopicsPage()),
                ],
              ),
            ]),
          ],
        ),
      ],
    ));
