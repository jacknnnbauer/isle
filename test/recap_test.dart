import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/recap.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/l10n/recap_strings.dart';
import 'package:podcast_app/screens/recap_page.dart';
import 'package:podcast_app/state/listen_log.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/recap_card.dart';

const _history = LoggedShow(title: '忽左忽右', category: '历史', bg: 0xFF22303C, fg: 0xFFE9B872);
const _news = LoggedShow(title: 'The Daily', category: 'News', bg: 0xFF3E5C4B, fg: 0xFFD9E4C8);

/// 造一份日志：[entries] 是 (时间, 节目, 秒)。
ListenLog _log(List<(DateTime, String, double)> entries, {Map<String, double> speeds = const {'1.00': 1}}) {
  final hours = <String, double>{};
  for (final (t, show, s) in entries) {
    final k = ListenLog.hourKey(t, show);
    hours[k] = (hours[k] ?? 0) + s;
  }
  return ListenLog(
    hours: hours,
    shows: const {'h': _history, 'n': _news},
    episodes: const {
      'h1': LoggedEpisode(showId: 'h', title: '第一集', durationSec: 3600, wallSec: 3600, contentSec: 7300),
      'h2': LoggedEpisode(showId: 'h', title: '第二集', durationSec: 3600, wallSec: 1800, contentSec: 1800),
      'n1': LoggedEpisode(showId: 'n', title: 'Ep', durationSec: 1800, wallSec: 1800, contentSec: 1800),
    },
    speeds: speeds,
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('回顾统计', () {
    final log = _log([
      (DateTime(2026, 3, 1, 23), 'h', 3600),
      (DateTime(2026, 3, 2, 23), 'h', 1800),
      (DateTime(2026, 3, 3, 0), 'h', 1800),
      (DateTime(2026, 3, 5, 8), 'n', 1800),
      (DateTime(2025, 12, 31, 22), 'n', 9999), // 去年的不算
    ], speeds: const {
      '1.25': 7200,
      '1.00': 1800
    });

    final r = Recap.compute(log, year: 2026, doneIds: {'h1', 'n1'});

    test('总时长、节目数、按月 / 小时 / 星期汇总，只算这一年', () {
      expect(r.totalSeconds, 9000);
      expect(r.shows, 2);
      expect(r.episodes, 3);
      expect(r.months[2], 9000);
      expect(r.hours[23], 5400);
      expect(r.peakHour, 23);
      expect(r.listenTime, ListenTime.lateNight);
      expect(r.weekdays[DateTime(2026, 3, 1).weekday - 1], 3600);
    });

    test('连续收听：3 月 1–3 日连续 3 天；听得最久的一天', () {
      expect(r.longestStreak, 3);
      expect(r.streakStart, DateTime(2026, 3, 1));
      expect(r.longestDay, DateTime(2026, 3, 1));
      expect(r.days, 4);
    });

    test('节目排行与类别占比', () {
      expect(r.topShows.map((s) => s.show.title), ['忽左忽右', 'The Daily']);
      expect(r.topShows.first.episodes, 2);
      expect(r.categories.first.$1, RecapCategory.history);
      expect(r.categories.first.$2, closeTo(0.8, 0.001));
    });

    test('听完率、常用倍速与省下的时间、重听过的单集', () {
      expect(r.completion, closeTo(2 / 3, 0.001));
      expect(r.favSpeed, 1.25);
      expect(r.savedSeconds, greaterThan(0));
      expect(r.replay?.title, '第一集');
      expect(r.replay?.plays, 2);
    });

    test('画像：深夜 + 历史 → 深夜考古学家 / The Midnight Archaeologist', () {
      expect({r.persona.first, r.persona.second}, contains(PersonaAxis.night));
      expect(r.persona.history, isTrue);
      expect(const RecapStrings(false).personaTitle(r.persona), '深夜考古学家');
      expect(const RecapStrings(true).personaTitle(r.persona), 'The Midnight\nArchaeologist');
      expect(r.traits, contains(Trait.nightOwl));
    });

    test('分类名归类：中英文、Apple 子分类都认', () {
      expect(categorize('History'), RecapCategory.history);
      expect(categorize('Society & Culture'), RecapCategory.society);
      expect(categorize('商业'), RecapCategory.business);
      expect(categorize('True Crime'), RecapCategory.story);
      expect(categorize('Daily News'), RecapCategory.news);
      expect(categorize(''), RecapCategory.other);
    });

    test('没有记录时为空', () {
      expect(Recap.compute(const ListenLog(), year: 2026).isEmpty, isTrue);
    });
  });

  group('收听日志', () {
    test('播放时按真实时间记下（缓冲不算），30 秒写一次盘，暂停时也写', () {
      fakeAsync((async) {
        SharedPreferences.setMockInitialValues({});
        late SharedPreferences prefs;
        SharedPreferences.getInstance().then((p) => prefs = p);
        async.flushMicrotasks();
        final c = ProviderContainer(overrides: [
          prefsProvider.overrideWithValue(prefs),
          audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        ]);
        final ep = sampleEpisodes.firstWhere((e) => e.audioUrl != null);
        c.read(playerProvider.notifier).play(ep);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 10));
        expect(c.read(listenLogProvider).isEmpty, isTrue, reason: '还没到 30 秒，先攒在内存里');
        async.elapse(const Duration(seconds: 21));
        final log = c.read(listenLogProvider);
        final secs = log.hours.values.fold(0.0, (a, b) => a + b);
        expect(secs, closeTo(30, 1));
        expect(log.shows[ep.showId]?.title, showById(ep.showId).title);
        expect(prefs.getString(StoreKeys.listenLog), isNotNull);

        async.elapse(const Duration(seconds: 5));
        c.read(playerProvider.notifier).toggle(); // 暂停
        async.flushMicrotasks();
        final after = c.read(listenLogProvider).hours.values.fold(0.0, (a, b) => a + b);
        expect(after, closeTo(35, 1));
        c.dispose();
      });
    });

    test('第一次启动时用已有的收听进度粗算一份', () async {
      final at = DateTime(2026, 5, 1, 21, 30);
      final ep = sampleEpisodes.first;
      SharedPreferences.setMockInitialValues({
        StoreKeys.progress: jsonEncode({
          ep.id: [600000, at.millisecondsSinceEpoch],
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final log = c.read(listenLogProvider);
      expect(log.hours[ListenLog.hourKey(at, ep.showId)], 600);
      expect(prefs.getString(StoreKeys.listenLog), isNotNull, reason: '粗算一次就存下来，不再重复算');
    });
  });

  group('入口卡', () {
    Future<ProviderContainer> pump(WidgetTester tester, {String locale = 'zh', ListenLog? log}) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        StoreKeys.settings: '{"onboarded": true, "locale": "$locale"}',
        if (log != null) StoreKeys.listenLog: jsonEncode(log.toJson()),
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
      await tester.tap(find.text(locale == 'en' ? 'Me' : '我的'));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(PodcastApp)));
    }

    final now = DateTime.now();
    final log = _log([
      (DateTime(now.year, 1, 2, 23), 'h', 3600 * 5),
      (DateTime(now.year, 1, 3, 23), 'n', 3600 * 2),
    ]);

    testWidgets('点一下、两下只轻弹轻震不跳转；0.6 秒内连点三下打开回顾', (tester) async {
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await pump(tester, log: log);
      final card = find.byType(RecapCard);
      expect(find.textContaining('走了 7 小时'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);

      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 700)); // 停顿太久，重新计数
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsNothing);
      expect(haptics, everyElement('HapticFeedbackType.selectionClick'));

      for (var i = 0; i < 3; i++) {
        await tester.tap(card);
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(RecapPage), findsOneWidget);
      expect(find.text('你的收听回顾'), findsOneWidget);
    });

    testWidgets('回顾页：点右边翻到下一屏、点左边回去；6 秒自动翻；关闭回到「我的」', (tester) async {
      await pump(tester, log: log);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(RecapCard));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('总收听时长'), findsNothing);

      await tester.tapAt(const Offset(350, 400));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('总收听时长'), findsOneWidget);

      await tester.tapAt(const Offset(30, 400));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('你的收听回顾'), findsOneWidget);

      await tester.pump(kRecapSlideDuration);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('总收听时长'), findsOneWidget, reason: '6 秒后自动翻页');

      // 一路翻到画像和分享页，每屏都不该溢出。
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(const Offset(350, 400));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      }
      expect(find.text('分享你的这一年'), findsOneWidget);
      final c = ProviderScope.containerOf(tester.element(find.byType(RecapPage)));
      expect(find.text(const RecapStrings(false).personaTitle(c.read(recapProvider).persona)), findsWidgets,
          reason: '分享卡上是画像称号');

      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.byType(RecapPage), findsNothing);
      expect(find.byType(RecapCard), findsOneWidget);
    });

    testWidgets('英文界面：英文文案；窄屏每屏都不溢出', (tester) async {
      await pump(tester, locale: 'en', log: log);
      tester.view.physicalSize = const Size(1080, 1920); // 360 × 640
      await tester.pumpAndSettle();
      expect(find.textContaining('This year, you spent'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(RecapCard));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Your year\nin listening'), findsOneWidget);
      for (var i = 0; i < 7; i++) {
        await tester.tapAt(const Offset(300, 320));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull, reason: 'slide ${i + 2}');
      }
      expect(find.text('SHARE YOUR YEAR'), findsOneWidget);
    });

    testWidgets('还没有记录：卡片提示先听一会儿，连点三下只提示不打开', (tester) async {
      await pump(tester);
      expect(find.textContaining('听一会儿'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(RecapCard));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(RecapPage), findsNothing);
      expect(find.text('还没有收听记录，先听一会儿吧'), findsOneWidget);
    });
  });
}
