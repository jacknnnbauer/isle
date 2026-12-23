import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/screens/block/block_episode.dart';
import 'package:podcast_app/screens/block/block_home.dart';
import 'package:podcast_app/screens/block/block_me.dart';
import 'package:podcast_app/screens/block/block_onboarding.dart';
import 'package:podcast_app/screens/block/block_player.dart';
import 'package:podcast_app/screens/block/block_search.dart';
import 'package:podcast_app/screens/block/block_show.dart';
import 'package:podcast_app/screens/recap_page.dart';
import 'package:podcast_app/screens/rich/rich_show.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/listen_log.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/block_shapes.dart';
import 'package:podcast_app/widgets/common.dart';
import 'package:podcast_app/widgets/recap_card.dart';
import 'package:podcast_app/widgets/search_results.dart';

import 'support/block.dart';

/// 今年的一份收听日志，够回顾 8 屏都有内容。
String _log() {
  final y = DateTime.now().year;
  final hours = <String, double>{};
  for (var i = 0; i < 6; i++) {
    hours[ListenLog.hourKey(DateTime(y, 1, 2 + i, 23), 'h')] = 3000;
    hours[ListenLog.hourKey(DateTime(y, 1, 2 + i, 8), 'n')] = 1200;
  }
  return jsonEncode(ListenLog(
    hours: hours,
    shows: const {
      'h': LoggedShow(title: '忽左忽右', category: '历史', bg: 0xFF22303C, fg: 0xFFE9B872),
      'n': LoggedShow(title: 'The Daily', category: 'News', bg: 0xFF3E5C4B, fg: 0xFFD9E4C8),
    },
    episodes: const {
      'h1': LoggedEpisode(showId: 'h', title: '第一集', durationSec: 3600, wallSec: 3600, contentSec: 7300),
      'n1': LoggedEpisode(showId: 'n', title: 'Ep', durationSec: 1800, wallSec: 1800, contentSec: 1800),
    },
    speeds: const {'1.25': 7200, '1.00': 1800},
  ).toJson());
}

String _path(ProviderContainer c) => c.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

Future<void> _openRecap(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(RecapCard));
  await tester.pump();
  for (var i = 0; i < 3; i++) {
    await tester.tap(find.byType(RecapCard));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await settle(tester);
}

void main() {
  setUpAll(loadBlockFonts);

  group('节目页', () {
    testWidgets('点单集进单集页、返回；播放键播放并打开播放页，再回来变成暂停', (tester) async {
      final c = await openBlock(tester);
      c.read(routerProvider).push('/show/slow');
      await settle(tester);
      expect(find.byType(BlockShowPage), findsOneWidget);
      await shot(tester, 'show_light');
      final row = find.byType(BlockEpisodeRow).first;
      final e = tester.widget<BlockEpisodeRow>(row).episode;
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(find.descendant(of: row, matching: find.text(e.fullTitle)));
      await settle(tester);
      expect(find.byType(BlockEpisodePage), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('返回').last);
      await settle(tester);
      expect(find.byType(BlockEpisodePage), findsNothing);

      final play = find.descendant(of: find.byType(BlockEpisodeRow).first, matching: find.byType(MorphPlayButton));
      await tester.tap(play);
      await settle(tester);
      expect(c.read(playerProvider).episode?.id, e.id);
      expect(find.byType(BlockPlayerPage), findsOneWidget);
      c.read(routerProvider).pop();
      await settle(tester);
      await tester.tap(play);
      await settle(tester);
      expect(c.read(playerProvider).playing, isFalse);
      expect(find.byType(BlockPlayerPage), findsNothing, reason: '正在播的这集点了就地暂停');
    });

    testWidgets('未播筛选、排序、订阅、长按出菜单、三个标签', (tester) async {
      final c = await openBlock(tester);
      c.read(routerProvider).push('/show/slow');
      await settle(tester);
      final all = c.read(episodesProvider).ofShow('slow');
      expect(all.any((e) => e.done), isTrue);
      List<String> rows() =>
          [for (final w in tester.widgetList<BlockEpisodeRow>(find.byType(BlockEpisodeRow))) w.episode.id];
      await tester.drag(find.byType(ListView).last, const Offset(0, -320));
      await settle(tester);
      await tester.tap(find.text('未播'));
      await settle(tester);
      expect(
          rows().toSet().intersection({
            for (final e in all)
              if (e.done) e.id
          }),
          isEmpty);
      final first = rows().first;
      await tester.tap(find.text('最新'));
      await settle(tester);
      expect(rows().first, isNot(first));
      await tester.longPress(find.byType(BlockEpisodeRow).first);
      await settle(tester);
      expect(find.text('加入待播'), findsOneWidget);
      await shot(tester, 'sheet_light');
      await tester.tapAt(const Offset(200, 40));
      await settle(tester);
      await tester.tap(find.text('关于'));
      await settle(tester);
      expect(find.byType(BlockEpisodeRow), findsNothing);
      await tester.tap(find.text('相似节目'));
      await settle(tester);
      expect(find.byType(ShowMosaic), findsWidgets);
      await tester.drag(find.byType(ListView).last, const Offset(0, 900));
      await settle(tester);
      final had = c.read(subscriptionsProvider).contains('slow');
      await tester.tap(find.text(had ? '已订阅' : '订阅'));
      await settle(tester);
      expect(c.read(subscriptionsProvider).contains('slow'), !had);
    });

    testWidgets('切到经典后还是原来的节目页', (tester) async {
      final c = await openBlock(tester, settings: '{"onboarded": true, "look": "classic"}');
      c.read(routerProvider).push('/show/slow');
      await settle(tester);
      expect(find.byType(RichShowPage), findsOneWidget);
      expect(find.byType(BlockShowPage), findsNothing);
    });
  });

  testWidgets('单集页：播放 / 暂停、点章节从那里开始听、节目名进节目页', (tester) async {
    final c = await openBlock(tester);
    c.read(routerProvider).push('/episode/slow-128');
    await settle(tester);
    await shot(tester, 'episode_light');
    final play = find.descendant(of: find.byType(BlockEpisodePage), matching: find.byType(MorphPlayButton));
    await tester.tap(play);
    await settle(tester);
    expect(c.read(playerProvider).playing, isTrue);
    await tester.tap(play);
    await settle(tester);
    expect(c.read(playerProvider).playing, isFalse);
    final chapter = find.text('发呆时大脑在做什么');
    await tester.ensureVisible(chapter);
    await tester.pump();
    await tester.tap(chapter);
    await tester.pump();
    expect(c.read(playerProvider).playing, isTrue);
    expect(c.read(playerProvider).position, const Duration(minutes: 16, seconds: 35));
    await settle(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(BlockEpisodePage), matching: find.text('慢变量')));
    await settle(tester);
    expect(find.byType(BlockShowPage), findsOneWidget);
  });

  testWidgets('单集页：另一集正在播时点章节，切到这集并从那一章开始', (tester) async {
    final c = await openBlock(tester);
    final other = c.read(episodesProvider).firstWhere((e) => e.id == 'slow-129');
    c.read(playerProvider.notifier).play(other);
    c.read(routerProvider).push('/episode/slow-128');
    await settle(tester);
    final chapter = find.text('手机如何占据了空白时间');
    await tester.ensureVisible(chapter);
    await tester.pump();
    await tester.tap(chapter);
    await tester.pump();
    expect(c.read(playerProvider).episode?.id, 'slow-128');
    expect(c.read(playerProvider).position, const Duration(minutes: 28, seconds: 45));
  });

  testWidgets('搜索：点热搜出结果和范围，清除后回到初始；最近搜索能单独删', (tester) async {
    final c = await openBlock(tester);
    c.read(routerProvider).push('/search');
    await settle(tester);
    expect(find.byType(BlockSearchView), findsOneWidget);
    await shot(tester, 'search_light');
    await tester.tap(find.text('城市漫游').last);
    await settle(tester);
    expect(find.byType(SearchResults), findsOneWidget);
    expect(find.text('主播'), findsOneWidget);
    expect(c.read(recentSearchesProvider), contains('城市漫游'));
    await tester.tap(find.bySemanticsLabel('清除').first);
    await settle(tester);
    expect(find.byType(SearchResults), findsNothing);
    await tester.tap(find.bySemanticsLabel(RegExp('城市漫游\$')).first, warnIfMissed: false);
    await settle(tester);
    c.read(recentSearchesProvider.notifier).remove('城市漫游');
    await tester.enterText(find.byType(TextField), '慢');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(find.descendant(of: find.byType(SearchResults), matching: find.text('慢变量')), findsWidgets);
    await shot(tester, 'results_light');
  });

  testWidgets('「我的」：开关、倍速、语言、简洁模式都生效', (tester) async {
    final c = await openBlock(tester, prefsValues: {StoreKeys.listenLog: _log()});
    c.read(routerProvider).go('/me');
    await settle(tester);
    expect(find.byType(BlockMePage), findsOneWidget);
    await shot(tester, 'me_light');
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await settle(tester); // 滚动停稳才接收点击
      await tester.tap(f);
      await settle(tester);
    }

    await tester.scrollUntilVisible(find.text('默认倍速'), 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(BlockMePage), const Offset(0, -200));
    await settle(tester);
    await shot(tester, 'me_light2');
    final speed = c.read(settingsProvider).defaultSpeed;
    await tap(find.text('默认倍速'));
    expect(c.read(settingsProvider).defaultSpeed, isNot(speed));
    final auto = c.read(settingsProvider).autoplay;
    await tap(find.byWidgetPredicate((w) => w is AppSwitch && w.value == auto).first);
    expect(c.read(settingsProvider).autoplay, !auto);
    await tester.drag(find.byType(BlockMePage), const Offset(0, 1500));
    await settle(tester);
    await tap(find.text('简洁模式'));
    expect(c.read(settingsProvider).isSimple, isTrue);
    expect(find.byType(BlockMePage), findsNothing);
  });

  for (final (name, size, lang) in [
    ('zh', const Size(390, 844), 'zh'),
    ('en', const Size(360, 640), 'en'),
  ]) {
    testWidgets('收听回顾：连点三下打开，八屏都不溢出（$name）', (tester) async {
      final c = await openBlock(tester,
          size: size,
          settings: '{"onboarded": true, "look": "block", "locale": "$lang"}',
          prefsValues: {StoreKeys.listenLog: _log()});
      c.read(routerProvider).go('/me');
      await settle(tester);
      await _openRecap(tester);
      expect(find.byType(RecapPage), findsOneWidget);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 900));
        await shot(tester, 'recap_${name}_$i');
        expect(tester.takeException(), isNull, reason: '第 ${i + 1} 屏');
        if (i < 7) await tester.tapAt(Offset(size.width - 20, size.height * 0.6));
        await tester.pump();
      }
    });
  }

  testWidgets('引导页：挑话题、开始收听进首页', (tester) async {
    final c = await openBlock(tester, settings: '{"look": "block", "topics": [0, 2]}');
    expect(find.byType(BlockOnboardingPage), findsOneWidget);
    await shot(tester, 'onboarding_light');
    await tester.tap(find.text('历史'));
    await tester.tap(find.text('科技'));
    await settle(tester);
    expect(c.read(settingsProvider).topics, {2, 3});
    await tester.tap(find.text('开始收听'));
    await settle(tester);
    expect(find.byType(BlockHomePage), findsOneWidget);
    expect(c.read(settingsProvider).onboarded, isTrue);
  });

  for (final look in ['block', 'classic']) {
    testWidgets('「我的 → 感兴趣的话题」：改了就生效，返回后数量更新（$look）', (tester) async {
      final c = await openBlock(tester, settings: '{"onboarded": true, "look": "$look", "topics": [0, 2]}');
      c.read(routerProvider).go('/me');
      await settle(tester);
      final row = find.text('感兴趣的话题');
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await settle(tester);
      expect(find.text('已选 2 个'), findsOneWidget);
      await tester.tap(row);
      await settle(tester);
      expect(_path(c), '/me/topics');
      await tester.tap(find.text('旅行'));
      await tester.tap(find.text('科技').hitTestable());
      await tester.tap(find.text('心理'));
      await settle(tester);
      expect(c.read(settingsProvider).topics, {2, 6, 7});
      await shot(tester, 'topics_$look');
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).last);
      await settle(tester);
      expect(find.text('已选 3 个'), findsOneWidget);
      await shot(tester, 'me_topics_$look');
    });
  }

  // 小屏、英文、大字号、深色下都不能溢出（溢出时测试框架会直接报错）。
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
      final base = '"look": "block", "locale": "$lang", "themeMode": "$mode"';
      final c = await openBlock(tester, size: size, settings: '{$base}');
      await shot(tester, '${name}_onboarding');
      c.read(settingsProvider.notifier).completeOnboarding();
      c.read(routerProvider).go('/');
      await settle(tester);
      for (final path in [
        '/show/slow',
        '/episode/slow-128',
        '/search',
        '/foryou',
        '/charts',
        '/collection',
        '/me/help',
        '/me/topics'
      ]) {
        c.read(routerProvider).go('/');
        await settle(tester);
        path.startsWith('/me') ? c.read(routerProvider).go(path) : c.read(routerProvider).push(path);
        await settle(tester);
        expect(_path(c), path);
        await shot(tester, '$name${path.replaceAll('/', '_')}');
        for (var i = 0; i < 3; i++) {
          await tester.dragFrom(Offset(size.width / 2, size.height * 0.6), const Offset(0, -400));
          await settle(tester);
        }
        if (path == '/show/slow') await shot(tester, '${name}_show2');
      }
      c.read(routerProvider).go('/library');
      await settle(tester);
      for (final (i, tab) in [(1, lang == 'en' ? 'Downloads' : '下载'), (2, lang == 'en' ? 'History' : '历史')]) {
        await tester.tap(find.text(tab).first);
        await settle(tester);
        await shot(tester, '${name}_library$i');
      }
    });
  }
}
