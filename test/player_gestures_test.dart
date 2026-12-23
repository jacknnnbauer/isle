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
import 'package:podcast_app/screens/rich/rich_player.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/cover_gestures.dart';

/// 播放页封面：双击播放 / 暂停（弹跳 + 中央闪现图标 + 轻震），不支持左右滑切集，下滑仍能收起。
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late List<Object?> haptics;

  Future<ProviderContainer> openPlayer(WidgetTester tester, {bool simple = false}) async {
    haptics = [];
    // 手机尺寸（默认 800×600 测试窗口太矮，播放页本来就放不下）。
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    SharedPreferences.setMockInitialValues({
      StoreKeys.settings: '{"onboarded": true${simple ? ', "uiMode": "simple"' : ''}}',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    final c = ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
    c.read(routerProvider).push('/player');
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> doubleTap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(f);
  }

  final cover = find.byType(CoverGestures);
  Finder flashIcon(IconData icon) => find.descendant(of: cover, matching: find.byIcon(icon));

  testWidgets('双击封面：播放，闪现播放图标并轻震；再双击暂停，闪现暂停图标；图标随后消失', (tester) async {
    final c = await openPlayer(tester);
    expect(c.read(playerProvider).playing, isFalse);

    await doubleTap(tester, cover);
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.read(playerProvider).playing, isTrue);
    expect(flashIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    await tester.pumpAndSettle();
    expect(flashIcon(Icons.play_arrow_rounded), findsNothing, reason: '约 600ms 后图标淡出移除');

    await doubleTap(tester, cover);
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.read(playerProvider).playing, isFalse);
    expect(flashIcon(Icons.pause_rounded), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('封面左右滑不再切换单集', (tester) async {
    final c = await openPlayer(tester);
    final before = c.read(playerProvider).episode!.id;
    await tester.fling(cover, const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    await tester.fling(cover, const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(c.read(playerProvider).episode!.id, before);
  });

  testWidgets('在封面上下滑仍能收起播放页（与双击不冲突）', (tester) async {
    await openPlayer(tester);
    expect(find.byType(RichPlayerPage), findsOneWidget);
    await tester.fling(cover, const Offset(0, 400), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(RichPlayerPage), findsNothing);
  });

  testWidgets('简洁模式播放页同样双击封面播放', (tester) async {
    final c = await openPlayer(tester, simple: true);
    await doubleTap(tester, cover);
    await tester.pumpAndSettle();
    expect(c.read(playerProvider).playing, isTrue);
    // 路由仍在播放页。
    expect(GoRouter.of(tester.element(cover)).canPop(), isTrue);
  });

  // 回归：封面只按宽度算大小时，360×640 的小屏上播放页底部溢出 47px。
  testWidgets('小屏（360×640）播放页不溢出', (tester) async {
    await openPlayer(tester);
    tester.view.physicalSize = const Size(1080, 1920);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(RichPlayerPage), findsOneWidget);
  });

  testWidgets('单击封面：一按下就微微压下去，松手弹回（略微放大再落定），不切换播放、不震', (tester) async {
    final c = await openPlayer(tester);
    double scale() {
      // 包着 Stack 的那层 Transform 是弹跳 × 按压的缩放（外面还有暂停时 0.92 的 AnimatedScale）。
      final t = tester.widget<Transform>(
          find.descendant(of: cover, matching: find.byWidgetPredicate((w) => w is Transform && w.child is Stack)));
      return t.transform.storage[0]; // x 方向缩放（getMaxScaleOnAxis 会算上 z 轴的 1）
    }

    expect(scale(), closeTo(1, 0.001));
    final g = await tester.startGesture(tester.getCenter(cover));
    await tester.pump(); // 动画从这一帧开始计时
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(), closeTo(CoverGestures.pressedScale, 0.002), reason: '按下立刻压下去，不等双击判定');

    await g.up();
    var max = 0.0;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      max = scale() > max ? scale() : max;
    }
    expect(max, greaterThan(1.0), reason: '回弹时略微过冲');
    await tester.pumpAndSettle();
    expect(scale(), closeTo(1, 0.001));
    expect(c.read(playerProvider).playing, isFalse, reason: '单击不切换播放');
    expect(haptics, isEmpty);
  });
}
