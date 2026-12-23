import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/rich/rich_search.dart';
import 'package:podcast_app/screens/rich/rich_show.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/common.dart';

/// 系统返回（含 Android 侧滑）。Android 13+ 的预测性返回要求 App 事先告诉系统「这次返回我来处理」
/// （SystemNavigator.setFrameworkHandlesBack）；告诉错了，侧滑就直接退回桌面。
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late List<bool> handlesBack;
  late List<String> systemCalls;

  Future<GoRouter> launch(WidgetTester tester) async {
    handlesBack = [];
    systemCalls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      systemCalls.add(call.method);
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') handlesBack.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    // SystemNavigator 会缓存上次的声明、值不变就不再发；先复位成 false，免得上一个测试的状态带进来。
    await SystemNavigator.setFrameworkHandlesBack(false);
    handlesBack.clear();
    systemCalls.clear();
    // 测试环境默认没有生命周期状态，框架这时不向系统声明；按真机设成「运行中」。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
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
    return container.read(routerProvider);
  }

  String location(GoRouter r) => r.routerDelegate.currentConfiguration.uri.toString();

  testWidgets('节目页里：告诉系统「返回由 App 处理」，系统返回回到首页而不是退出', (tester) async {
    final router = await launch(tester);
    router.push('/show/slow');
    await tester.pumpAndSettle();
    expect(handlesBack.lastOrNull ?? false, isTrue, reason: '最后一次声明是 false 时，Android 侧滑会直接退回桌面');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(location(router), '/');
    expect(systemCalls, isNot(contains('SystemNavigator.pop')));
  });

  testWidgets('资料库 Tab 根页按返回：先回首页 Tab；首页根页要连续滑两次才退出（防误触）', (tester) async {
    final router = await launch(tester);
    router.go('/library');
    await tester.pumpAndSettle();
    expect(handlesBack.lastOrNull ?? false, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(location(router), '/');
    expect(systemCalls, isNot(contains('SystemNavigator.pop')));

    // 首页根页第一次：不退出，提示「再滑一次退出」并轻震。
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(systemCalls, isNot(contains('SystemNavigator.pop')), reason: '第一次可能是误触');
    expect(find.text('再滑一次退出'), findsOneWidget);
    expect(systemCalls, contains('HapticFeedback.vibrate'));

    // 2 秒内第二次：退出。
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(systemCalls, contains('SystemNavigator.pop'), reason: '连续两次才退出 App');
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('从搜索打开节目，返回回到搜索页', (tester) async {
    final router = await launch(tester);
    router.push('/search');
    await tester.pumpAndSettle();
    // 和搜索结果点开节目走同一个函数。
    openShow(tester.element(find.byType(RichSearchPage)), 'slow');
    await tester.pumpAndSettle();
    expect(find.byType(RichShowPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    // push 进来的页面不反映在 location 上，直接看屏幕上是哪一页。
    expect(find.byType(RichShowPage), findsNothing);
    expect(find.byType(RichSearchPage).hitTestable(), findsOneWidget, reason: '应回到搜索页，而不是首页');
  });
}
