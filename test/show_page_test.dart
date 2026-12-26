import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/models.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/rss.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/help_page.dart';
import 'package:podcast_app/screens/rich/rich_show.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/common.dart';
import 'package:podcast_app/widgets/episode_row.dart';
import 'package:podcast_app/widgets/tabs.dart';

const _rss = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Preview Show</title>
<item><title>First episode</title><guid>p1</guid><pubDate>Mon, 02 Nov 2026 08:00:00 GMT</pubDate>
<enclosure url="https://cdn.test/p1.mp3" type="audio/mpeg"/></item>
</channel></rss>''';

/// 假网络层：等测试放行后返回解析好的节目（或失败）。
/// 不走真实下载：下载流上的「无数据超时」在界面测试的假时钟里不会结束。
class _GatedRemote extends Remote {
  _GatedRemote(this.gate, this.fail) : super(MockClient((_) async => http.Response('', 404)));
  final Future<void> Function() gate;
  final bool Function() fail;

  @override
  Future<FetchedFeed> fetchFeed(String feedUrl,
      {String? preferImage,
      String? appleId,
      Map<String, String> Function()? knownIds,
      void Function(Feed early)? onEarly,
      Feed? cached}) async {
    await gate();
    if (fail()) throw const NetworkException('HTTP 503');
    final feed = parseFeed(_rss, feedUrl: feedUrl);
    return (feed: feed, cacheJson: jsonEncode(feed.toJson()));
  }
}

/// 节目页：没读过的节目立刻打开（不再整页挡住等 RSS）；订阅 / 最新一集两个按钮等宽、字号一致。
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// [gate] 完成前服务器不返回；[fail] 为真时返回 503。
  late Completer<void> gate;
  var fail = false;

  Future<ProviderContainer> launch(WidgetTester tester, {String locale = 'zh'}) async {
    tester.view.physicalSize = const Size(1170, 2532); // 390 × 844
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    gate = Completer<void>();
    fail = false;
    SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true, "locale": "$locale"}'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        // 内存缓存：写磁盘是真实 I/O，在界面测试的假时钟里不会完成。
        feedCacheProvider.overrideWithValue(FeedCache.memory()),
        remoteProvider.overrideWithValue(_GatedRemote(() => gate.future, () => fail)),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
  }

  /// 和 openAnyShow 对没读过的节目做的一样：登记预览、后台读取、进节目页。
  Future<void> openPreview(WidgetTester tester, ProviderContainer c, String feedUrl) async {
    final show = previewShow(feedUrl: feedUrl, title: 'Preview Show', author: 'Some Host');
    registerPreviewShow(show);
    unawaited(c.read(feedLoadProvider.notifier).load(feedUrl));
    c.read(routerProvider).push('/show/${show.id}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> settleLoad(WidgetTester tester, ProviderContainer c) async {
    for (var i = 0; i < 50 && c.read(feedLoadProvider).values.contains(FeedLoad.loading); i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('没读过的节目：立刻进节目页显示名字和主播，单集处显示加载中；读完出现单集', (tester) async {
    final c = await launch(tester);
    await openPreview(tester, c, 'https://p.test/rss');
    expect(find.byType(RichShowPage), findsOneWidget);
    expect(find.text('Preview Show'), findsWidgets);
    expect(find.text('Some Host'), findsOneWidget);
    expect(find.text('正在读取节目…'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing, reason: '不再弹出整页挡住的进度框');

    gate.complete();
    await settleLoad(tester, c);
    expect(find.text('正在读取节目…'), findsNothing);
    expect(find.text('First episode'), findsOneWidget);
  });

  testWidgets('读取失败：单集处显示原因和重试，重试成功后出现单集', (tester) async {
    final c = await launch(tester);
    fail = true;
    gate.complete();
    await openPreview(tester, c, 'https://p.test/rss');
    await settleLoad(tester, c);
    expect(find.text('网络不可用，请稍后再试'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('重新加载'));
    await settleLoad(tester, c);
    expect(find.text('First episode'), findsOneWidget);
  });

  Future<void> expectButtonsMatch(WidgetTester tester, String left, String right) async {
    final l = find.ancestor(of: find.text(left), matching: find.byType(PillButton));
    final r = find.ancestor(of: find.text(right), matching: find.byType(PillButton));
    expect(tester.getSize(l).width, moreOrLessEquals(tester.getSize(r).width, epsilon: 0.5), reason: '两个按钮等宽');
    expect(tester.getSize(l).height, tester.getSize(r).height);
    // 文字没有被等比缩小：渲染高度一致。
    expect(tester.getSize(find.text(left)).height, tester.getSize(find.text(right)).height, reason: '字号一致');
  }

  testWidgets('「已订阅」和「最新一集」等宽、字号一致', (tester) async {
    final c = await launch(tester);
    c.read(routerProvider).push('/show/slow');
    await tester.pumpAndSettle();
    await expectButtonsMatch(tester, '已订阅', '最新一集');
  });

  testWidgets('英文「Subscribed」和「Latest」等宽、字号一致（截图里曾一宽一窄、一大一小）', (tester) async {
    final c = await launch(tester, locale: 'en');
    gate.complete();
    await openPreview(tester, c, 'https://p.test/rss');
    await settleLoad(tester, c);
    await expectButtonsMatch(tester, 'Subscribe', 'Latest');
    await tester.tap(find.text('Subscribe'));
    await settleLoad(tester, c);
    await tester.pump(const Duration(milliseconds: 400));
    await expectButtonsMatch(tester, 'Subscribed', 'Latest');
    expect(GoRouter.of(tester.element(find.byType(RichShowPage))).canPop(), isTrue);
  });

  group('节目页下半部分', () {
    late List<Object?> haptics;
    void recordHaptics(WidgetTester tester) {
      haptics = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    }

    testWidgets('Tab 只写「单集 / 关于 / 相似节目」不带数量；Tab 上方不再重复简介', (tester) async {
      final c = await launch(tester);
      c.read(routerProvider).push('/show/slow');
      await tester.pumpAndSettle();
      for (final t in ['单集', '关于', '相似节目']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.textContaining(RegExp(r'^单集 \d')), findsNothing);
      expect(find.text(showById('slow').description), findsNothing, reason: '简介只在「关于」里');
    });

    testWidgets('点「关于」：轻震、下划线滑过去、显示完整简介；切回「单集」列表回来', (tester) async {
      final c = await launch(tester);
      recordHaptics(tester);
      c.read(routerProvider).push('/show/slow');
      await tester.pumpAndSettle();
      final line = find.descendant(of: find.byType(ShowTabs), matching: find.byType(AnimatedPositioned));
      final before = tester.getRect(line).left;

      await tester.tap(find.text('关于'));
      await tester.pump(); // 动画从下一帧开始计时
      await tester.pump(const Duration(milliseconds: 120));
      final mid = tester.getRect(line).left;
      await tester.pumpAndSettle();
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(mid, greaterThan(before), reason: '下划线在动画中');
      expect(tester.getRect(line).left, greaterThan(mid));
      expect(find.text(showById('slow').description), findsOneWidget);
      expect(find.byType(EpisodeRow), findsNothing);

      await tester.tap(find.text('单集'));
      await tester.pumpAndSettle();
      expect(find.byType(EpisodeRow), findsWidgets);
    });

    testWidgets('「未播」只留没播完的；排序在「最新 / 最早」间切换并反转顺序', (tester) async {
      final c = await launch(tester);
      final eps = c.read(episodesProvider).ofShow('slow');
      c.read(progressProvider.notifier).save(eps.first.id, eps.first.duration); // 第一集标为已听
      c.read(routerProvider).push('/show/slow');
      await tester.pumpAndSettle();
      expect(find.text(eps.first.fullTitle), findsOneWidget);

      await tester.tap(find.text('未播'));
      await tester.pumpAndSettle();
      expect(find.text(eps.first.fullTitle), findsNothing);
      await tester.tap(find.text('全部'));
      await tester.pumpAndSettle();

      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y(eps[0].fullTitle), lessThan(y(eps[1].fullTitle)));
      await tester.tap(find.text('最新'));
      await tester.pumpAndSettle();
      expect(find.text('最早'), findsOneWidget);
      await tester.scrollUntilVisible(find.text(eps[0].fullTitle), 300, scrollable: find.byType(Scrollable).first);
      expect(y(eps[1].fullTitle), lessThan(y(eps[0].fullTitle)), reason: '最早的在前');
    });
  });

  testWidgets('「我的」有版本号一行，点了进帮助页', (tester) async {
    await launch(tester);
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(appVersion), 300, scrollable: find.byType(Scrollable).first);
    // 再往上推一点，别让这一行压在悬浮底栏下面。
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('版本'), findsOneWidget);
    await tester.tap(find.text(appVersion));
    await tester.pumpAndSettle();
    expect(find.byType(HelpPage), findsOneWidget);
  });
}
