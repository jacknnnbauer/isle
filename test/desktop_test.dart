import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/block/block_show.dart';
import 'package:podcast_app/screens/desktop/desktop_board.dart';
import 'package:podcast_app/screens/desktop/desktop_player.dart';
import 'package:podcast_app/desktop_binding.dart';
import 'package:podcast_app/data/models.dart';
import 'package:podcast_app/state/dock.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/widgets/block_dock.dart';
import 'package:podcast_app/state/window.dart';
import 'package:podcast_app/widgets/desktop_popup.dart';
import 'package:podcast_app/widgets/mini_player.dart';
import 'package:podcast_app/widgets/now_playing_panel.dart';
import 'package:podcast_app/widgets/scroll_hide_dock.dart';
import 'package:podcast_app/widgets/search_results.dart';
import 'package:podcast_app/widgets/show_notes.dart';
import 'package:podcast_app/widgets/window_bar.dart';

import 'support/block.dart';

const _window = Size(1280, 790);

String _settings(String layout, {String locale = 'zh', String theme = 'light'}) =>
    '{"onboarded": true, "look": "block", "desktopLayout": "$layout", "locale": "$locale", "themeMode": "$theme"}';

void desktopTest(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

void main() {
  setUpAll(loadBlockFonts);

  void go(ProviderContainer c, String to) => c.read(routerProvider).go(to);

  for (final layout in DesktopLayout.values) {
    desktopTest('${layout.name}：各页面在大小窗口里都放得下，没有手机底栏', (tester) async {
      final c = await openBlock(tester, size: _window, settings: _settings(layout.name));
      expect(find.byType(BlockDock), findsNothing);
      expect(find.byType(layout == DesktopLayout.topBar ? NowPlayingBar : NowPlayingColumn), findsOneWidget);
      expect(find.byType(DesktopBoard), layout == DesktopLayout.board ? findsOneWidget : findsNothing);
      for (final (name, path) in [
        ('home', '/'),
        ('show', '/show/slow'),
        ('library', '/library'),
        ('me', '/me'),
        ('search', '/search'),
        ('episode', '/episode/slow-128'),
        ('player', '/player'),
      ]) {
        go(c, path);
        await settle(tester);
        await shot(tester, '${layout.name}_$name');
        expect(tester.takeException(), isNull, reason: path);
        tester.view.physicalSize = const Size(884, 582) * 2; // 最小窗口（去掉边框）
        await settle(tester);
        await shot(tester, '${layout.name}_${name}_small');
        expect(tester.takeException(), isNull, reason: '$path 最小窗口');
        tester.view.physicalSize = _window * 2;
        await settle(tester);
      }
      go(c, '/');
      await settle(tester);
    });

    desktopTest('${layout.name}：英文深色也放得下', (tester) async {
      final c = await openBlock(tester, size: _window, settings: _settings(layout.name, locale: 'en', theme: 'dark'));
      for (final path in ['/', '/me', '/library']) {
        go(c, path);
        await settle(tester);
        await shot(tester, '${layout.name}_en${path.replaceAll('/', '_')}');
        expect(tester.takeException(), isNull, reason: path);
      }
    });
  }

  desktopTest('在「我的」里换布局：停在原来的页面，选择记下来', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('columns'));
    go(c, '/me');
    await settle(tester);
    for (final (label, layout) in [
      ('顶栏', DesktopLayout.topBar),
      ('一屏', DesktopLayout.board),
      ('三栏', DesktopLayout.columns),
    ]) {
      await tester.tap(find.text(label));
      await settle(tester);
      expect(c.read(settingsProvider).desktopLayout, layout);
      expect(Settings.fromJson(c.read(settingsProvider).toJson()).desktopLayout, layout);
      expect(find.text('窗口布局'), findsOneWidget);
    }
  });

  desktopTest('左栏点另一档节目直接换过去；播放时不跳到播放页', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('columns'));
    go(c, '/show/slow');
    await settle(tester);
    go(c, '/show/breath');
    await settle(tester);
    expect(tester.widget<BlockShowPage>(find.byType(BlockShowPage)).showId, 'breath');
    await tester.tap(find.text('最新一集'));
    await settle(tester);
    expect(c.read(playerProvider).playing, isTrue);
    expect(find.byType(DesktopPlayerPage), findsNothing);
    expect(find.byType(BlockShowPage), findsOneWidget);
    c.read(playerProvider.notifier).pause();
    await settle(tester);
  });

  desktopTest('键盘：空格、方向键、Ctrl+K、Esc；打字时空格不抢', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('topBar'));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.read(playerProvider).playing, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.read(playerProvider).playing, isFalse);
    final before = c.read(playerProvider).position;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.read(playerProvider).position - before, const Duration(seconds: 30));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.read(playerProvider).playing, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(TextField), findsNothing);
  });

  desktopTest('底部播放条展开大播放页，Esc 收起', (tester) async {
    await openBlock(tester, size: _window, settings: _settings('topBar'));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await settle(tester);
    expect(find.byType(DesktopPlayerPage), findsOneWidget);
    expect(find.byType(NowPlayingBar), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(DesktopPlayerPage), findsNothing);
    expect(find.byType(NowPlayingBar), findsOneWidget);
  });

  /// 记下界面发给系统窗口的请求。
  List<String> windowCalls(WidgetTester tester) {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(WindowController.channel, (call) async {
      if (call.method != 'opacity') {
        calls.add(call.arguments == null ? call.method : '${call.method} ${call.arguments}');
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(WindowController.channel, null));
    return calls;
  }

  desktopTest('窗口按钮：每种布局和大播放页都有，拖空白处移动窗口，双击最大化', (tester) async {
    final calls = windowCalls(tester);
    final c = await openBlock(tester, size: _window, settings: _settings('columns'));
    for (final layout in DesktopLayout.values) {
      c.read(settingsProvider.notifier).setDesktopLayout(layout);
      for (final path in ['/', '/player']) {
        go(c, path);
        await settle(tester);
        calls.clear();
        for (final icon in [Icons.remove_rounded, Icons.crop_square_rounded, Icons.close_rounded]) {
          await tester.tap(find.descendant(of: find.byType(WindowButtons), matching: find.byIcon(icon)));
          await tester.pump();
        }
        expect(calls, ['minimize', 'toggleMaximize', 'close'], reason: '$layout $path');
        calls.clear();
        final blank = tester.getTopLeft(find.byType(WindowButtons)) + const Offset(-4, 10);
        await tester.dragFrom(blank, const Offset(-30, 20));
        await tester.pump(const Duration(milliseconds: 400));
        expect(calls, ['drag'], reason: '$layout $path');
        calls.clear();
        await tester.tapAt(blank);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(blank);
        await tester.pump(const Duration(milliseconds: 400));
        expect(calls, ['toggleMaximize'], reason: '$layout $path');
      }
    }
  });

  for (final (layout, locale) in [
    (DesktopLayout.topBar, 'zh'),
    (DesktopLayout.columns, 'zh'),
    (DesktopLayout.topBar, 'en'),
  ]) {
    desktopTest('${layout.name} $locale：搜索在导航胶囊里展开，回车搜索，Esc 收回', (tester) async {
      final c = await openBlock(tester, size: _window, settings: _settings(layout.name, locale: locale));
      final name = 'nav_${layout.name}_$locale';
      expect(find.byType(TextField), findsNothing);
      await shot(tester, '${name}_0');
      await tester.tap(find.byIcon(Icons.search_rounded).first);
      for (var i = 1; i <= 6; i++) {
        await tester.pump(const Duration(milliseconds: 70));
        await shot(tester, '${name}_$i');
        expect(tester.takeException(), isNull);
      }
      await settle(tester);
      // 只有胶囊里这一个输入框，而且已经能打字。
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.enterText(field, '慢变量');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      await shot(tester, '${name}_result');
      tester.takeException();
      expect(c.read(recentSearchesProvider).first, '慢变量');
      expect(find.byType(SearchResults), findsOneWidget);

      // 从结果进了节目页，再搜索先退回搜索页。
      c.read(routerProvider).push('/search/show/slow');
      await settle(tester);
      expect(find.byType(BlockShowPage), findsOneWidget);
      await tester.tap(field);
      await tester.enterText(field, '深呼吸');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(find.byType(BlockShowPage), findsNothing);
      expect(c.read(recentSearchesProvider).first, '深呼吸');
      expect(find.byType(SearchResults), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(TextField), findsNothing);

      // 再打开是空的；点叉号也能收回。
      await tester.tap(find.byIcon(Icons.search_rounded).first);
      await settle(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      await tester.tap(find.descendant(
          of: find.ancestor(of: field, matching: find.byType(Row)).first, matching: find.byIcon(Icons.close_rounded)));
      await settle(tester);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  desktopTest('迷你小窗：能播放、拖动，回到大窗口还停在原来的页面', (tester) async {
    final calls = windowCalls(tester);
    final c = await openBlock(tester, size: _window, settings: _settings('columns'));
    go(c, '/show/slow');
    await settle(tester);
    await tester.tap(find.byIcon(Icons.picture_in_picture_alt_rounded));
    await settle(tester);
    expect(calls, ['setMini true']);
    tester.view.physicalSize = MiniPlayer.size * 2;
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(find.byType(BlockShowPage), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(tester);
    expect(c.read(playerProvider).playing, isTrue);
    await shot(tester, 'mini');
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('暂停'));
    await tester.pump();
    expect(c.read(playerProvider).playing, isFalse);
    calls.clear();
    await tester.dragFrom(const Offset(60, 70), const Offset(30, 10));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, ['drag']);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(const Offset(60, 70));
      // 真窗口先变大，界面再换回来。
      if (i == 1) tester.view.physicalSize = _window * 2;
      await tester.pump(const Duration(milliseconds: 150));
    }
    await settle(tester);
    expect(calls.last, 'setMini false');
    expect(find.byType(MiniPlayer), findsNothing);
    expect(find.byType(BlockShowPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  desktopTest('右栏的「更多」和睡眠定时在鼠标旁边弹出菜单，盖在外框上面', (tester) async {
    await openBlock(tester, size: _window, settings: _settings('columns'));
    final panel = find.byType(NowPlayingColumn);
    for (final icon in [Icons.more_horiz_rounded, Icons.bedtime_outlined]) {
      await tester.tap(find.descendant(of: panel, matching: find.byIcon(icon)));
      await settle(tester);
      expect(find.byType(ListTile), findsWidgets);
      expect(desktopPopupOpen, isTrue);
      await shot(tester, 'menu_${icon.codePoint}');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(ListTile), findsNothing);
      expect(desktopPopupOpen, isFalse);
    }
  });

  desktopTest('播放条的「更多」：菜单整个在窗口里，不变暗；点空白处关掉，点一项就执行', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('topBar'));
    final more = find.descendant(of: find.byType(NowPlayingBar), matching: find.byIcon(Icons.more_horiz_rounded));
    await tester.tap(more);
    await settle(tester);
    await shot(tester, 'menu_topBar');
    final items = find.byType(ListTile);
    for (var i = 0; i < items.evaluate().length; i++) {
      final box = tester.getRect(items.at(i));
      expect(
          (Offset.zero & _window).contains(box.topLeft) && (Offset.zero & _window).contains(box.bottomRight), isTrue);
    }
    await tester.tapAt(const Offset(200, 300));
    await settle(tester);
    expect(items, findsNothing);
    expect(c.read(routerProvider).state.uri.path, '/');
    await tester.tap(more);
    await settle(tester);
    await tester.tap(items.first);
    await settle(tester);
    expect(items, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final layout in DesktopLayout.values) {
    desktopTest('${layout.name}：大播放页从正在播放那块长开，收起时缩回去，中途反悔也行', (tester) async {
      final c = await openBlock(tester, size: _window, settings: _settings(layout.name));
      final router = c.read(routerProvider);
      router.go('/library');
      await settle(tester);
      for (final (i, wait) in [40, 80, 100, 100, 120].indexed) {
        if (i == 0) router.push('/player');
        await tester.pump();
        await tester.pump(Duration(milliseconds: wait));
        await shot(tester, 'grow_${layout.name}_$i');
        expect(tester.takeException(), isNull);
      }
      // 展开途中外框还在，大播放页只有一份。
      expect(find.byType(DesktopPlayerPage), findsOneWidget);
      await settle(tester);
      expect(find.byType(DesktopPlayerPage), findsOneWidget);
      expect(find.byType(NowPlayingColumn), findsNothing);
      router.pop();
      for (final (i, wait) in [20, 60, 100, 100, 120].indexed) {
        await tester.pump();
        await tester.pump(Duration(milliseconds: wait));
        await shot(tester, 'shrink_${layout.name}_$i');
        expect(tester.takeException(), isNull);
        expect(find.byType(DesktopPlayerPage), findsOneWidget);
      }
      await settle(tester);
      expect(find.byType(DesktopPlayerPage), findsNothing);
      // 展开到一半就按 Esc，再马上打开。
      router.push('/player');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      router.push('/player');
      await settle(tester);
      expect(find.byType(DesktopPlayerPage), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(DesktopPlayerPage), findsNothing);
      expect(router.routerDelegate.currentConfiguration.last.matchedLocation, '/library');
      expect(tester.takeException(), isNull);
    });
  }

  desktopTest('切标签、换节目、换布局、进回顾：动画途中不报错，停下来只剩新的一页', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('topBar'));
    Future<void> step(String name, VoidCallback act) async {
      act();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        await shot(tester, 'step_${name}_$i');
        expect(tester.takeException(), isNull, reason: name);
      }
    }

    await step('me', () => go(c, '/me'));
    await step('library', () => go(c, '/library'));
    await step('home', () => go(c, '/'));
    await settle(tester);
    await step('show', () => go(c, '/show/slow'));
    await settle(tester);
    await step('show2', () => go(c, '/show/breath'));
    await settle(tester);
    expect(find.byType(BlockShowPage), findsOneWidget);
    await step('layout', () => c.read(settingsProvider.notifier).setDesktopLayout(DesktopLayout.columns));
    expect(find.byType(RawImage), findsWidgets);
    await settle(tester);
    await step('recap', () => c.read(routerProvider).push('/recap'));
    await settle(tester);
    await step('back', () => c.read(routerProvider).pop());
    await settle(tester);
    expect(find.byType(NowPlayingColumn), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  desktopTest('顶栏：往下滑收起导航、内容铺到窗口顶，往回滑或鼠标到最上边就回来', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('topBar'));
    bool shown() => c.read(dockVisibleProvider);
    final page = find.byType(Scrollable).first;
    expect(tester.getTopLeft(find.byType(ScrollHideDock).first).dy, 0);
    await tester.drag(page, const Offset(0, -300));
    await settle(tester);
    expect(shown(), isFalse);
    // 收起后原来的位置点不到导航，窗口按钮也一起收走。
    final hidden = tester.getCenter(find.text('资料库').first);
    expect(hidden.dy, lessThan(0));
    expect(tester.getBottomLeft(find.byType(WindowButtons)).dy, lessThan(0));
    await shot(tester, 'scrolled_topBar');
    await tester.drag(page, const Offset(0, 80));
    await settle(tester);
    expect(shown(), isTrue);
    await tester.drag(page, const Offset(0, -200));
    await settle(tester);
    expect(shown(), isFalse);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(600, 300));
    await mouse.moveTo(const Offset(600, 4));
    await settle(tester);
    expect(shown(), isTrue);
    await tester.tap(find.text('资料库').first);
    await settle(tester);
    expect(c.read(routerProvider).state.uri.path, '/library');
    await mouse.removePointer();
  });

  desktopTest('简介：点时间轴的一行从那里开始听，并高亮', (tester) async {
    final c = await openBlock(tester, size: _window, settings: _settings('topBar'));
    final e = c.read(episodesProvider).firstWhere((x) => x.id == 'slow-128');
    final long = Episode(
      id: e.id,
      showId: e.showId,
      number: e.number,
      title: e.title,
      dateLabel: '',
      duration: e.duration,
      audioUrl: e.audioUrl,
      summary: '这期聊聊发呆这件小事，以及它为什么重要。发呆的时候，大脑其实一点也没有闲着，只是换了一种工作方式。\n'
          '两位研究者从各自的实验讲起，也聊到了日常生活里容易做到的几个练习。\n'
          '🕙 时间轴00:30 跟研究者吃饭聊天，大脑得全速运转\n06:15 2015年就开始研究AI，她最早看到了什么？\n'
          '24:05 为什么刷手机不算休息\n35:36 五个小练习\n'
          '📡 嘉宾介绍张三，认知神经科学研究者。\n主持人：李四\n📖 本期提到\n• 《发呆的力量》\n• 《注意力》',
    );
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(200, 90, 200, 120),
              child: ShowNotes(episode: long, active: const Color(0xFF2B44FF), onActive: Colors.white),
            ),
          ),
        ));
    await settle(tester);
    await tester.tap(find.text('为什么刷手机不算休息'));
    await settle(tester);
    expect(c.read(playerProvider).position.inSeconds, inInclusiveRange(24 * 60 + 5, 24 * 60 + 10));
    expect(c.read(playerProvider).playing, isTrue);
    await shot(tester, 'notes');
    expect(tester.takeException(), isNull);
    c.read(playerProvider.notifier).pause();
    await settle(tester);
  });

  test('滚轮：一格拆成先快后慢的很多步，总量不变；反向时丢掉没滚完的', () {
    final steps = <double>[];
    final wheel = WheelSmoother((e) => steps.add(e.scrollDelta.dy));
    wheel.add(const PointerScrollEvent(scrollDelta: Offset(0, 100)));
    while (wheel.active) {
      wheel.advance(1 / 60);
    }
    expect(steps.length, inInclusiveRange(10, 30));
    expect(steps.first, greaterThan(steps[5]));
    expect(steps.reduce((a, b) => a + b), closeTo(100, 0.01));
    wheel.add(const PointerScrollEvent(scrollDelta: Offset(0, 100)));
    wheel.advance(1 / 60);
    steps.clear();
    wheel.add(const PointerScrollEvent(scrollDelta: Offset(0, -100)));
    while (wheel.active) {
      wheel.advance(1 / 60);
    }
    expect(steps.reduce((a, b) => a + b), closeTo(-100, 0.01));
  });
}
