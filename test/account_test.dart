import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/sync/sync_service.dart';

import 'support/fakes.dart';

Future<void> _pumpMe(WidgetTester tester, List<Override> extra) async {
  SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true}'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      ...extra,
    ],
    child: const PodcastApp(),
  ));
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('我的'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('登录服务没开通：面板说明原因，点登录提示未开通', (tester) async {
    await _pumpMe(tester, const []);
    expect(find.text('本机用户'), findsOneWidget);

    await tester.tap(find.text('登录同步'));
    await tester.pumpAndSettle();
    expect(find.text('登录以同步订阅和收听进度'), findsOneWidget);
    expect(find.text('登录服务暂未开通，数据会继续保存在本机'), findsOneWidget);

    await tester.tap(find.text('通过 Google 登录'));
    await tester.pumpAndSettle();
    // 面板里的说明 + 按钮下方的错误提示，两处都必须可见（hitTestable：在最上层、没被面板挡住）。
    // 回归：曾用提示条显示，结果被登录面板挡住，用户看不到。
    expect(find.text('登录服务暂未开通，数据会继续保存在本机').hitTestable(), findsNWidgets(2));
  });

  testWidgets('登录 → 资料卡显示账号与同步状态 → 退出登录回到本机用户', (tester) async {
    final auth = FakeAuth();
    await _pumpMe(tester, [
      authBackendProvider.overrideWithValue(auth),
      syncBackendProvider.overrideWithValue(FakeCloud()),
    ]);

    await tester.tap(find.text('登录同步'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('通过 Google 登录'));
    await tester.pumpAndSettle();

    expect(find.text('登录以同步订阅和收听进度'), findsNothing, reason: '登录成功后面板关闭');
    expect(find.text('a@test.com'), findsOneWidget);
    expect(find.text('已同步'), findsOneWidget);

    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    expect(find.text('本机用户'), findsOneWidget);
    expect(find.text('已退出登录，订阅和进度仍保存在本机'), findsOneWidget);
  });
}
