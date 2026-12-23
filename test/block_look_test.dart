import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/block/block_home.dart';
import 'package:podcast_app/screens/block/block_player.dart';
import 'package:podcast_app/screens/rich/rich_home.dart';
import 'package:podcast_app/screens/rich/rich_player.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/state/tones.dart';
import 'package:podcast_app/theme/block.dart';
import 'package:podcast_app/widgets/block_dock.dart';
import 'package:podcast_app/widgets/block_shapes.dart';
import 'package:podcast_app/widgets/glass_dock.dart';
import 'package:podcast_app/widgets/show_wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/block.dart';

void main() {
  setUpAll(loadBlockFonts);

  group('封面颜色对到八个色块', () {
    test('常见封面色', () {
      expect(nearestTone(const Color(0xFFC8432A)), BlockTone.tomato);
      expect(nearestTone(const Color(0xFFE3AC2E)), BlockTone.sun);
      expect(nearestTone(const Color(0xFF23378F)), BlockTone.blue);
      expect(nearestTone(const Color(0xFF2C9C76)), BlockTone.green);
      expect(nearestTone(const Color(0xFFA9D8F0)), BlockTone.sky);
      expect(nearestTone(const Color(0xFF8E60CE)), BlockTone.lilac);
      expect(nearestTone(const Color(0xFFB8447F)), BlockTone.pink);
    });

    test('黑白灰没有对应颜色；按 id 分的颜色每次一样', () {
      expect(nearestTone(const Color(0xFF777777)), isNull);
      expect(nearestTone(Colors.black), isNull);
      expect(toneFromId('abc'), toneFromId('abc'));
    });

    test('每个颜色上的字都看得清（对比度 ≥ 4.5）', () {
      double ratio(Color a, Color b) {
        final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
        return x > y ? x / y : y / x;
      }

      for (final t in BlockTone.values) {
        for (final bg in [t.light, t.dark]) {
          expect(ratio(t.on, bg), greaterThanOrEqualTo(4.5), reason: '$t');
          expect(ratio(Color.alphaBlend(t.onSoft, bg), bg), greaterThanOrEqualTo(4.5), reason: '$t 次要文字');
        }
      }
    });

    test('算过的颜色存在本机，下次直接用；坏数据不影响', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ToneStore(prefs).put('u1', BlockTone.green);
      expect(ToneStore(prefs)['u1'], BlockTone.green);
      await prefs.setString(StoreKeys.tones, '坏的');
      expect(ToneStore(prefs)['u1'], isNull);
    });
  });

  group('外观切换', () {
    testWidgets('没存过外观的老用户默认进色块；存过经典的保持经典', (tester) async {
      defaultAppLook = AppLook.block;
      addTearDown(() => defaultAppLook = AppLook.classic);
      expect(Settings.fromJson(const {'onboarded': true}).look, AppLook.block);
      expect(Settings.fromJson(const {'look': 'classic'}).look, AppLook.classic);
      expect(const Settings(uiMode: UiMode.simple).isBlock, isFalse);
    });

    testWidgets('「我的」里切回经典：首页、底栏、播放页都是原来的，并且记住', (tester) async {
      final c = await openBlock(tester);
      expect(find.byType(BlockHomePage), findsOneWidget);
      expect(find.byType(BlockDock), findsOneWidget);
      c.read(routerProvider).go('/me');
      await settle(tester);
      await tester.ensureVisible(find.text('经典'));
      await tester.tap(find.text('经典'));
      await settle(tester);
      expect(find.byType(GlassDock), findsOneWidget);
      expect(find.byType(BlockDock), findsNothing);
      expect(c.read(prefsProvider).getString(StoreKeys.settings), contains('"look":"classic"'));
      c.read(routerProvider).go('/');
      await settle(tester);
      expect(find.byType(RichHomePage), findsOneWidget);
      c.read(routerProvider).push('/player');
      await settle(tester);
      expect(find.byType(RichPlayerPage), findsOneWidget);
    });
  });

  group('首页', () {
    testWidgets('接着听的播放键就地播放 / 暂停；底栏能切页', (tester) async {
      final c = await openBlock(tester);
      final play = find.descendant(of: find.byType(BlockHomePage), matching: find.byType(MorphPlayButton)).first;
      expect(c.read(playerProvider).playing, isFalse);
      await tester.tap(play);
      await settle(tester);
      expect(c.read(playerProvider).playing, isTrue);
      expect(find.byType(BlockPlayerPage), findsNothing);
      await shot(tester, 'home_light');
      await tester.tap(play);
      await settle(tester);
      expect(c.read(playerProvider).playing, isFalse);
      await tester.drag(find.byType(BlockHomePage), const Offset(0, -640));
      await settle(tester);
      await shot(tester, 'home_light2');
      await tester.drag(find.byType(BlockHomePage), const Offset(0, 640));
      await settle(tester);
      await tester.tap(find.descendant(of: find.byType(BlockDock), matching: find.text('资料库')));
      await settle(tester);
      expect(find.byType(ShowWallet), findsOneWidget);
    });
  });

  testWidgets('底栏按住左右滑：首页 → 资料库 → 我的，再滑回来；滑一点点就松手回原位', (tester) async {
    final c = await openBlock(tester);
    String where() => c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;
    Finder tab(String label) => find.descendant(of: find.byType(BlockDock), matching: find.text(label));
    double pill() => tester.getCenter(find.byKey(const ValueKey('dock-pill'))).dx;
    Future<void> slide(String from, double dx) async {
      await tester.timedDrag(tab(from), Offset(dx, 0), const Duration(milliseconds: 600));
      await settle(tester);
    }

    final step = tester.getCenter(tab('我的')).dx - tester.getCenter(tab('资料库')).dx;
    final start = pill();
    await slide('首页', step);
    expect(where(), '/library');
    expect(pill(), greaterThan(start));
    await slide('资料库', step);
    expect(where(), '/me');
    await slide('我的', -2 * step);
    expect(where(), '/');
    expect(pill(), moreOrLessEquals(start, epsilon: 1));
    await slide('首页', 25);
    expect(where(), '/');
    expect(pill(), moreOrLessEquals(start, epsilon: 1));

    // 拖动途中黄块跟着手指走，还没松手不切页。
    final g = await tester.startGesture(tester.getCenter(tab('首页')));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(Offset(step / 10, 0));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(pill(), greaterThan(start + step * 0.6));
    expect(where(), '/');
    await g.up();
    await settle(tester);
    expect(where(), '/library');
  });

  group('资料库卡包', () {
    testWidgets('点一下抽出来，再点进节目页', (tester) async {
      final c = await openBlock(tester);
      c.read(routerProvider).go('/library');
      await settle(tester);
      final wallet = tester.widget<ShowWallet>(find.byType(ShowWallet));
      final first = wallet.shows.first;
      final before = tester.getSize(find.byType(ShowWallet)).height;
      final title = find.descendant(of: find.byType(ShowWallet), matching: find.text(first.title));
      await tester.tap(title);
      await settle(tester);
      expect(tester.getSize(find.byType(ShowWallet)).height, greaterThan(before));
      await shot(tester, 'library_light');
      await tester.tap(title);
      await settle(tester);
      expect(
          c.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation, '/library/show/${first.id}');
    });
  });

  group('播放页', () {
    testWidgets('按钮都有反应：播放、±秒、倍速、拖进度', (tester) async {
      final c = await openBlock(tester);
      c.read(routerProvider).push('/player');
      await settle(tester);
      expect(find.byType(BlockPlayerPage), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(BlockPlayerPage), matching: find.byType(MorphPlayButton)));
      await settle(tester);
      expect(c.read(playerProvider).playing, isTrue);
      await shot(tester, 'player_light');
      final before = c.read(playerProvider).position;
      await tester.tap(find.text('+30'));
      await tester.pump();
      expect(c.read(playerProvider).position - before, greaterThanOrEqualTo(const Duration(seconds: 29)));
      final speed = c.read(playerProvider).speed;
      await tester.tap(find.text('1×'));
      await tester.pump();
      expect(c.read(playerProvider).speed, isNot(speed));
      // 假播放器不认播放中的跳转，先暂停再拖。
      c.read(playerProvider.notifier).toggle();
      await settle(tester);
      final bar = tester.getRect(find.byType(WavySeekBar));
      await tester.tapAt(bar.centerLeft + Offset(bar.width * 0.75, 0));
      await settle(tester);
      expect(c.read(playerProvider).progress, closeTo(0.75, 0.03));
    });
  });

  testWidgets('波浪线：播放时一直在动，暂停后拉平停下', (tester) async {
    tester.view.physicalSize = const Size(780, 200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Widget line(bool playing) => MaterialApp(
          home: ColoredBox(
            color: BlockTone.blue.light,
            child: Center(
              child:
                  WavyLine(value: 0.5, playing: playing, color: BlockTone.sun.light, track: Colors.white38, height: 30),
            ),
          ),
        );
    await tester.pumpWidget(line(true));
    await settle(tester);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await shot(tester, 'wave');
    await tester.pumpWidget(line(false));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  // 每一页在小屏、英文、大字号下都不能溢出（溢出时测试框架会直接报错）。
  for (final (name, size, lang, scale) in [
    ('small', const Size(360, 640), 'zh', 1.0),
    ('en', const Size(360, 740), 'en', 1.0),
    ('bigtext', const Size(390, 844), 'zh', 1.3),
    ('dark', const Size(390, 844), 'zh', 1.0),
  ]) {
    testWidgets('不溢出：$name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final mode = name == 'dark' ? 'dark' : 'light';
      final c = await openBlock(tester,
          size: size, settings: '{"onboarded": true, "look": "block", "locale": "$lang", "themeMode": "$mode"}');
      for (final path in ['/', '/library', '/me']) {
        c.read(routerProvider).go(path);
        await settle(tester);
        await shot(tester, '${name}_${path.length > 1 ? path.substring(1) : 'home'}');
        for (var i = 0; i < 4; i++) {
          await tester.dragFrom(Offset(size.width / 2, size.height * 0.6), const Offset(0, -500));
          await settle(tester);
        }
      }
      if (c.read(playerProvider).episode != null) {
        c.read(routerProvider).push('/player');
        await settle(tester);
        expect(find.byType(BlockPlayerPage), findsOneWidget);
        await shot(tester, '${name}_player');
      }
    });
  }
}
