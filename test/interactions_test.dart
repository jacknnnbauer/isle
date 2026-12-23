import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/discover_pages.dart';
import 'package:podcast_app/screens/episode_page.dart';
import 'package:podcast_app/screens/help_page.dart';
import 'package:podcast_app/screens/rich/rich_home.dart';
import 'package:podcast_app/screens/rich/rich_player.dart';
import 'package:podcast_app/screens/rich/rich_show.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/play_actions.dart';

/// 界面上「看起来能点」的地方都要有反应。
/// 每条：点了进到哪一页，返回回到哪里。
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<ProviderContainer> launch(WidgetTester tester) async {
    // 高一点的窗口，少滚动。
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true}'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    for (var i = 0; i < 12 && f.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
      await tester.pumpAndSettle();
    }
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  group('首页', () {
    testWidgets('编辑精选整张卡片 → 合集页；合集页「收听合集」播第一个节目的最新一集，其余进待播', (tester) async {
      final c = await launch(tester);
      await scrollTo(tester, find.text('城市、空间与地方记忆：编辑部的周末收听清单。'));
      await tester.tap(find.text('城市、空间与地方记忆：编辑部的周末收听清单。').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(CollectionPage), findsOneWidget);

      await tester.tap(find.text('收听合集').hitTestable());
      await tester.pumpAndSettle();
      // 合集是 城市漫游者 / 边界实验室 / 慢变量；示例里城市漫游者没有单集，跳过。
      final eps = c.read(episodesProvider);
      expect(c.read(playerProvider).episode?.id, eps.ofShow('edge').first.id);
      expect(c.read(queueProvider), [eps.ofShow('slow').first.id], reason: '其余节目的最新一集进待播');
    });

    testWidgets('「查看全部」→ 为你推荐页；「完整榜单」→ 榜单页（中文列出全部示例节目）；返回回首页', (tester) async {
      await launch(tester);
      await tester.tap(find.text('查看全部'));
      await tester.pumpAndSettle();
      expect(find.byType(ForYouPage), findsOneWidget);
      await back(tester);
      expect(find.byType(RichHomePage).hitTestable(), findsOneWidget);

      await scrollTo(tester, find.text('完整榜单'));
      await tester.tap(find.text('完整榜单').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(ChartsPage), findsOneWidget);
      await back(tester);
      expect(find.byType(ChartsPage), findsNothing);
    });

    testWidgets('榜单行点封面也能进节目页', (tester) async {
      await launch(tester);
      final bar = showById('bar');
      await scrollTo(tester, find.text(bar.title));
      final row = find.ancestor(of: find.text(bar.title).hitTestable(), matching: find.byType(Row)).last;
      // 点这一行最左侧（名次后面的封面位置）。
      final rect = tester.getRect(row);
      await tester.tapAt(Offset(rect.left + 70, rect.center.dy));
      await tester.pumpAndSettle();
      expect(find.byType(RichShowPage), findsOneWidget);
    });
  });

  group('资料库', () {
    testWidgets('最近更新：点行进单集详情，点行尾播放键才播放', (tester) async {
      final c = await launch(tester);
      await tester.tap(find.text('资料库'));
      await tester.pumpAndSettle();
      final ep = c.read(episodesProvider).firstWhere((e) => e.id == 'slow-129');
      await scrollTo(tester, find.text(ep.fullTitle));
      await tester.tap(find.text(ep.fullTitle).hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(EpisodePage), findsOneWidget);
      await back(tester);

      final row = find.ancestor(of: find.text(ep.fullTitle).hitTestable(), matching: find.byType(Row)).first;
      await tester.tap(find.descendant(of: row, matching: find.byType(PlayCircleButton)).first);
      await tester.pumpAndSettle();
      expect(c.read(playerProvider).episode?.id, 'slow-129');
    });

    testWidgets('资料库只有 订阅 / 下载 / 历史 三个 Tab；点 Tab 轻震一次', (tester) async {
      await launch(tester);
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.text('资料库'));
      await tester.pumpAndSettle();
      expect(find.text('播放列表'), findsNothing);
      for (final t in ['订阅', '下载', '历史']) {
        expect(find.text(t), findsOneWidget);
      }
      await tester.tap(find.text('历史'));
      await tester.pumpAndSettle();
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('待播列表平时不显示；加入待播后出现在「订阅」页最上面', (tester) async {
      final c = await launch(tester);
      await tester.tap(find.text('资料库'));
      await tester.pumpAndSettle();
      expect(find.text('待播'), findsNothing);
      c.read(queueProvider.notifier).add('edge-1');
      await tester.pumpAndSettle();
      expect(find.text('待播'), findsOneWidget);
      final edge = c.read(episodesProvider).firstWhere((e) => e.id == 'edge-1');
      expect(find.text(edge.fullTitle), findsWidgets);
    });
  });

  group('我的', () {
    testWidgets('资料卡片 → 登录面板；帮助与反馈 → 帮助页，点问题展开答案', (tester) async {
      await launch(tester);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('本机用户'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await back(tester);

      await scrollTo(tester, find.text('帮助与反馈'));
      await tester.tap(find.text('帮助与反馈').hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(HelpPage), findsOneWidget);
      await tester.tap(find.text('没有网络时能听吗？'));
      await tester.pumpAndSettle();
      expect(find.textContaining('自动下载（仅 Wi‑Fi）'), findsOneWidget);
      await back(tester);
      expect(find.byType(HelpPage), findsNothing);
    });
  });

  testWidgets('播放页：点标题 → 单集详情，返回回到播放页；点节目名 → 节目页', (tester) async {
    final c = await launch(tester);
    final GoRouter router = c.read(routerProvider);
    final ep = c.read(playerProvider).episode!;
    router.push('/player');
    await tester.pumpAndSettle();
    await tester.tap(find.text(ep.fullTitle));
    await tester.pumpAndSettle();
    expect(find.byType(EpisodePage), findsOneWidget);
    await back(tester);
    expect(find.byType(EpisodePage), findsNothing);
    expect(find.byType(RichPlayerPage).hitTestable(), findsOneWidget);

    await tester.tap(find.text(showById(ep.showId).title).hitTestable().last); // 封面上也印着节目名，点下方那行
    await tester.pumpAndSettle();
    expect(find.byType(RichShowPage), findsOneWidget);
  });
}
