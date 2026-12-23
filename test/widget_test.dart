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
import 'package:podcast_app/router.dart';
import 'package:podcast_app/state/dock.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/now_playing_orb.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('首次启动显示引导页', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // 测试里不接真实播放器：BaseAudioHandler 的方法都是空操作。
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('开始收听'), findsOneWidget);
  });

  // 回归：引导页曾用 IntrinsicHeight 包 Wrap，话题高度算少了，「开始收听」压在话题上。
  for (final (w, h) in [(360.0, 640.0), (393.0, 852.0)]) {
    testWidgets('引导页 ${w.toInt()}×${h.toInt()}：不滚动，按钮在话题下方不重叠', (tester) async {
      tester.view.physicalSize = Size(w * 3, h * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        ],
        child: const PodcastApp(),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Scrollable), findsNothing, reason: '引导页不应该能滚动');
      final button = tester.getRect(find.text('开始收听'));
      final lastTopic = tester.getRect(find.text('心理'));
      expect(button.top, greaterThan(lastTopic.bottom), reason: '按钮压在话题上了');
      expect(button.bottom, lessThanOrEqualTo(h), reason: '按钮超出屏幕');
    });
  }

  testWidgets('完成引导后再启动直接进首页', (tester) async {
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
    expect(find.text('开始收听'), findsNothing);
    expect(find.text('发现'), findsOneWidget);
  });

  // 回归：面板选项曾用页面的 context 关闭面板，把「我的」页本身关掉，导致黑屏。
  testWidgets('「我的」里打开 OPML 面板并选择后，页面仍在', (tester) async {
    // 「我的」顶部有回顾卡，用手机尺寸，免得下面的行在 800×600 测试窗口里被底栏挡住。
    tester.view.physicalSize = const Size(1179, 2556);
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
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('导入 / 导出 OPML'), 300, scrollable: find.byType(Scrollable).first);
    // 滚到刚露头时还在屏幕边缘（可能被底栏挡住），再往上推一点。
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('导入 / 导出 OPML'));
    await tester.pumpAndSettle();
    // 只有示例订阅，没有可导出的 RSS：选「导出」应关掉面板并提示，不触发系统分享。
    await tester.tap(find.text('导出 OPML'));
    await tester.pumpAndSettle();
    expect(find.text('还没有可以导出的 RSS 订阅'), findsOneWidget);
    expect(find.text('导入 / 导出 OPML'), findsOneWidget); // 页面还在，没有被一起关掉
  });

  // 回归：在详情页滑动藏起底栏后返回，底栏曾一直不出现。
  testWidgets('详情页里底栏被滑走后返回，底栏重新出现', (tester) async {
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
    final container = ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
    final GoRouter router = container.read(routerProvider);

    router.push('/show/slow');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(container.read(dockVisibleProvider), isFalse, reason: '往下滑应把底栏藏起来');

    router.pop();
    await tester.pumpAndSettle();
    expect(container.read(dockVisibleProvider), isTrue);
  });

  testWidgets('节目页顶部按钮行跟底栏一起：下滑收起、回滑出现', (tester) async {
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
    final container = ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
    final GoRouter router = container.read(routerProvider);
    final back = find.byIcon(Icons.arrow_back_ios_new_rounded).hitTestable();

    router.push('/show/slow');
    await tester.pumpAndSettle();
    expect(back, findsOneWidget);

    await tester.drag(find.byType(Scrollable).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(back, findsNothing, reason: '往下滑时返回 / 分享那一行应收起');

    await tester.drag(find.byType(Scrollable).last, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(back, findsOneWidget, reason: '回滑时应重新出现');
  });

  Future<ProviderContainer> launchHome(WidgetTester tester) async {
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

  testWidgets('搜索页往下滑时右下角播放圈收起，回滑出现', (tester) async {
    final container = await launchHome(tester);
    final GoRouter router = container.read(routerProvider);
    router.push('/search');
    await tester.pumpAndSettle();
    final orb = find.byType(NowPlayingOrb).hitTestable();
    expect(orb, findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(orb, findsNothing, reason: '往下滑应收起播放圈');

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(orb, findsOneWidget);
  });

  testWidgets('设置里点默认倍速：1× → 1.25×，并有一次轻震', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await launchHome(tester);
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('默认倍速'), 200, scrollable: find.byType(Scrollable).first);
    // 滚到刚露头时还在屏幕边缘（可能被底栏挡住），再往上推一点。
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('1×'), findsOneWidget);
    await tester.tap(find.text('默认倍速'));
    await tester.pumpAndSettle();
    expect(find.text('1.25×'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
  });

  testWidgets('节目页点「订阅」有一次轻震', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final container = await launchHome(tester);
    final GoRouter router = container.read(routerProvider);
    router.push('/show/edge'); // 示例里默认没订阅
    await tester.pumpAndSettle();
    await tester.tap(find.text('订阅'));
    await tester.pumpAndSettle();
    expect(find.text('已订阅'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });
}
