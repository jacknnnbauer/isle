import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/app.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/state/discover.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/common.dart';

/// 假目录：榜单内容和是否断网都可在测试里改。
class FakeCatalog implements PodcastCatalog {
  List<SearchResult> charts = const [];
  bool offline = false;
  int chartCalls = 0;

  /// 取哪个分类时报错；按顺序记下取过的分类。
  final failGenres = <int>{};
  final genres = <int>[];

  /// 每次请求是英文（美区）还是中文（中国区）。
  final regions = <String>[];

  /// 按分类取榜时返回的内容（分类 id → 节目）。
  Map<int, List<SearchResult>> genreCharts = {};

  @override
  Future<List<SearchResult>> topCharts({required bool english, int limit = 10, int? genre}) async {
    chartCalls++;
    regions.add(english ? 'US' : 'CN');
    if (genre != null) genres.add(genre);
    if (offline || failGenres.contains(genre)) throw const NetworkException('offline');
    return genre == null ? charts : genreCharts[genre] ?? const [];
  }

  @override
  Future<List<SearchResult>> lookup(List<String> ids, {required bool english}) async {
    regions.add(english ? 'US' : 'CN');
    if (offline) throw const NetworkException('offline');
    return [
      for (final id in ids)
        SearchResult(
            title: id, author: '', feedUrl: 'https://x.test/$id', imageUrl: 'https://img.test/$id.jpg', itunesId: id),
    ];
  }
}

SearchResult _show(String id, String title) =>
    SearchResult(itunesId: id, title: title, author: 'Someone', category: 'News', feedUrl: 'https://feeds.test/$id');

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Apple 接口解析', () {
    test('榜单 JSON 取出按名次排列的 id', () {
      const json = '{"feed":{"results":[{"id":"3","name":"C"},{"id":"1","name":"A"}]}}';
      expect(parseChartIds(json), ['3', '1']);
    });

    test('lookup 按传入顺序返回，查不到 / 没有 RSS 的跳过', () async {
      final remote = Remote(MockClient((req) async {
        expect(req.url.queryParameters['id'], '2,1,9');
        // 接口返回的顺序和请求不同；9 没有 feedUrl。
        return http.Response(
          jsonEncode({
            'results': [
              {'collectionId': 1, 'collectionName': 'One', 'feedUrl': 'https://a.test/1'},
              {'collectionId': 9, 'collectionName': 'Paid'},
              {'collectionId': 2, 'collectionName': 'Two', 'feedUrl': 'https://a.test/2'},
            ],
          }),
          200,
        );
      }));
      final r = await remote.lookup(['2', '1', '9'], english: true);
      expect(r.map((x) => x.title), ['Two', 'One']);
      expect(r.first.itunesId, '2');
    });
  });

  group('发现页内容', () {
    late FakeCatalog catalog;

    Future<ProviderContainer> launch({required String locale, Map<String, Object> extra = const {}}) async {
      SharedPreferences.setMockInitialValues(
          {StoreKeys.settings: '{"onboarded": true, "locale": "$locale"}', ...extra});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        catalogProvider.overrideWithValue(catalog),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => catalog = FakeCatalog());

    test('中文界面用示例节目，不请求网络', () async {
      final c = await launch(locale: 'zh');
      final d = c.read(discoverProvider);
      expect(d.charts.map((s) => s.id), ['bar', 'echo', 'joke', 'slow', 'breath', 'edge']);
      await Future<void>.delayed(Duration.zero);
      expect(catalog.chartCalls, 0);
    });

    test('英文界面：推荐是英文节目，榜单取回来后显示并带上封面', () async {
      catalog.charts = [_show('100', 'The Daily'), _show('200', 'Crime Junkie')];
      final c = await launch(locale: 'en');
      final first = c.read(discoverProvider);
      expect(first.recommended.first.title, 'This American Life');
      expect(first.picks.map((s) => s.title), ['99% Invisible', 'Radiolab', 'Hidden Brain']);
      expect(first.chartsStatus, ChartsStatus.loading);

      await c.read(discoverProvider.notifier).refresh();
      final d = c.read(discoverProvider);
      expect(d.charts.map((s) => s.title), ['The Daily', 'Crime Junkie']);
      expect(d.chartsStatus, ChartsStatus.ready);
      expect(d.recommended.first.imageUrl, 'https://img.test/201671138.jpg');
    });

    test('断网时保留上次的榜单；从来没取到过才显示加载失败', () async {
      catalog.charts = [_show('100', 'The Daily')];
      final c = await launch(locale: 'en');
      await c.read(discoverProvider.notifier).refresh();

      // 重启 App 后断网：先显示缓存，刷新失败也不清空。
      catalog.offline = true;
      final prefs = c.read(prefsProvider);
      final c2 = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        catalogProvider.overrideWithValue(catalog),
      ]);
      addTearDown(c2.dispose);
      expect(c2.read(discoverProvider).charts.map((s) => s.title), ['The Daily']);
      await c2.read(discoverProvider.notifier).refresh();
      expect(c2.read(discoverProvider).charts.map((s) => s.title), ['The Daily']);
      expect(c2.read(discoverProvider).recommended.first.imageUrl, 'https://img.test/201671138.jpg');

      final fresh = await launch(locale: 'en');
      await fresh.read(discoverProvider.notifier).refresh();
      expect(fresh.read(discoverProvider).charts, isEmpty);
      expect(fresh.read(discoverProvider).chartsStatus, ChartsStatus.failed);
    });
  });

  testWidgets('英文首页显示英文推荐、精选和美区榜单', (tester) async {
    final catalog = FakeCatalog()..charts = [_show('100', 'The Daily'), _show('200', 'Crime Junkie')];
    SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true, "locale": "en"}'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        catalogProvider.overrideWithValue(catalog),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('This American Life'), findsWidgets);
    expect(find.text('Three shows that change how you see things'), findsOneWidget);
    // 中文示例的推荐（午夜图书馆）、精选文案和榜单（商业小酒馆、冷笑话研究所）不该出现在英文首页。
    for (final zh in ['午夜图书馆', '商业小酒馆', '冷笑话研究所', '十期节目，\n读懂城市的另一面']) {
      expect(find.text(zh), findsNothing, reason: zh);
    }
    await tester.scrollUntilVisible(find.text('Crime Junkie'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('The Daily'), findsOneWidget);
  });

  // 回归：英文「Play collection」按钮在窄屏手机上超出屏幕（0.1.10 用户截图）。
  testWidgets('窄屏英文首页：编辑精选的按钮完整在屏幕内，不溢出', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 × 780
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true, "locale": "en"}'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
        catalogProvider.overrideWithValue(FakeCatalog()),
      ],
      child: const PodcastApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.text('Play'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final button = tester.getRect(find.ancestor(of: find.text('Play'), matching: find.byType(PillButton)));
    expect(button.right, lessThanOrEqualTo(360 - 20), reason: '按钮右边要留在卡片内');
  });

  // 正式运行不开示例数据：中文首页也是真实播客。
  group('正式运行（不开示例数据）', () {
    setUp(() => showDemoContent = false);
    tearDown(() => showDemoContent = true);

    Future<(ProviderContainer, FakeCatalog)> launchZh({String topics = '[]'}) async {
      final catalog = FakeCatalog()..charts = [_show('1582119137', '岩中花述'), _show('1455784513', '凹凸电波')];
      SharedPreferences.setMockInitialValues(
          {StoreKeys.settings: '{"onboarded": true, "locale": "zh", "topics": $topics}'});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        catalogProvider.overrideWithValue(catalog),
        audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      ]);
      addTearDown(c.dispose);
      return (c, catalog);
    }

    test('中文首页：推荐与精选是真实中文播客，榜单取中国区，封面补上', () async {
      final (c, catalog) = await launchZh();
      final first = c.read(discoverProvider);
      expect(first.recommended.map((x) => x.title), contains('忽左忽右'));
      expect(first.picks.map((x) => x.title), ['城市有意思', '东腔西调', '一席']);
      expect(first.recommended.every((x) => x.feedUrl != null), isTrue, reason: '都有真实 RSS');

      await c.read(discoverProvider.notifier).refresh();
      final d = c.read(discoverProvider);
      expect(d.charts.map((x) => x.title), ['岩中花述', '凹凸电波']);
      expect(catalog.regions.toSet(), {'CN'});
      expect(d.recommended.first.imageUrl, 'https://img.test/1493503146.jpg');
    });

    test('为你推荐按所选话题来：轮流取各话题热门，去重，不和精选重复', () async {
      final (c, catalog) = await launchZh(topics: '[0, 7]');
      catalog.genreCharts = {
        1318: [_show('1', '硅谷101'), _show('9', '两边都有'), _show('676106704', '一席')],
        1517: [_show('2', '动点心思'), _show('9', '两边都有')],
      };
      expect(c.read(discoverProvider).recommended.first.title, '忽左忽右', reason: '还没取到时先显示编辑推荐');
      await c.read(discoverProvider.notifier).refresh();
      expect(c.read(discoverProvider).recommended.map((x) => x.title), ['硅谷101', '动点心思', '两边都有']);

      // 重启：先显示缓存，当天不再重复请求；换了话题才重新取。
      ProviderContainer restart() {
        final c2 = ProviderContainer(overrides: [
          prefsProvider.overrideWithValue(c.read(prefsProvider)),
          catalogProvider.overrideWithValue(catalog),
        ]);
        addTearDown(c2.dispose);
        return c2;
      }

      catalog.genres.clear();
      final c2 = restart();
      expect(c2.read(discoverProvider).recommended.first.title, '硅谷101');
      await c2.read(discoverProvider.notifier).refresh(force: false);
      expect(catalog.genres, isEmpty);
      c2.read(settingsProvider.notifier).toggleTopic(0);
      expect(c2.read(discoverProvider).recommended.first.title, '忽左忽右');
      await c2.read(discoverProvider.notifier).refresh(force: false);
      expect(catalog.genres.toSet(), {1517});
      expect(c2.read(discoverProvider).recommended.map((x) => x.title), ['动点心思', '两边都有']);
    });

    testWidgets('连着改几个话题，停手后才取一次', (tester) async {
      final (c, catalog) = await launchZh(topics: '[0]');
      catalog.genreCharts = {
        1320: [_show('3', '壮游者')]
      };
      c.read(discoverProvider);
      await tester.pump(const Duration(seconds: 2));
      catalog.genres.clear();
      for (final t in [0, 1, 6, 1]) {
        c.read(settingsProvider.notifier).toggleTopic(t);
        c.read(discoverProvider);
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(catalog.genres, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(catalog.genres, [1320]);
      expect(c.read(discoverProvider).recommended.map((x) => x.title), ['壮游者']);
    });

    test('有的话题没取到：用取到的，下次打开再补；全部失败时保留上次的推荐', () async {
      final (c, catalog) = await launchZh(topics: '[0, 6]');
      catalog
        ..genreCharts = {
          1318: [_show('1', '硅谷101')],
          1320: [_show('3', '壮游者')],
        }
        ..failGenres.add(1320);
      await c.read(discoverProvider.notifier).refresh();
      expect(c.read(discoverProvider).recommended.map((x) => x.title), ['硅谷101']);
      catalog.failGenres.clear();
      await c.read(discoverProvider.notifier).refresh(force: false);
      expect(c.read(discoverProvider).recommended.map((x) => x.title), ['硅谷101', '壮游者']);
      catalog.offline = true;
      await c.read(discoverProvider.notifier).refresh();
      expect(c.read(discoverProvider).recommended.map((x) => x.title), ['硅谷101', '壮游者']);
    });

    for (final mode in ['"look": "block"', '"look": "classic"', '"uiMode": "simple"']) {
      testWidgets('没听过节目时，历史页有提示（$mode）', (tester) async {
        SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true, "locale": "zh", $mode}'});
        final prefs = await SharedPreferences.getInstance();
        await tester.pumpWidget(ProviderScope(
          overrides: [
            prefsProvider.overrideWithValue(prefs),
            audioHandlerProvider.overrideWithValue(TestAudioHandler()),
            catalogProvider.overrideWithValue(FakeCatalog()),
          ],
          child: const PodcastApp(),
        ));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(mode.contains('simple') ? find.bySemanticsLabel('资料库').last : find.text('资料库').last);
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('历史'));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1)); // 上一帧只是让切换动画起步，这一帧才走完
        expect(find.text('听过的单集会出现在这里，随时接着听。'), findsOneWidget);
        if (mode.contains('simple')) return;
        await tester.tap(find.text('去发现节目').hitTestable());
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('为你推荐').hitTestable(), findsOneWidget);
      });
    }

    test('中文分类榜、完整榜单也取中国区', () async {
      final (c, catalog) = await launchZh();
      catalog.genreCharts = {
        1318: [_show('1', '硅谷101')]
      };
      expect((await c.read(categoryShowsProvider(0).future)).single.title, '硅谷101');
      expect((await c.read(fullChartsProvider.future)).map((x) => x.title), ['岩中花述', '凹凸电波']);
      expect(catalog.regions.toSet(), {'CN'});
    });

    test('首次安装：没有示例节目、示例订阅和「继续收听」的示例单集', () async {
      final (c, _) = await launchZh();
      expect(c.read(showSamplesProvider), isFalse);
      expect(c.read(subscriptionsProvider), isEmpty);
      expect(c.read(showsProvider), isEmpty);
      expect(c.read(episodesProvider), isEmpty);
      expect(c.read(playerProvider).episode, isNull);
    });
  });
}
