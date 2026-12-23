import 'dart:convert';

import 'package:flutter/widgets.dart';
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
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/router.dart';
import 'package:podcast_app/state/discover.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/widgets/common.dart';
import 'package:podcast_app/widgets/episode_row.dart';

import 'discover_test.dart' show FakeCatalog;

Episode _ep(String id, String showId, {DateTime? published, Duration listened = Duration.zero}) => Episode(
      id: id,
      showId: showId,
      number: '',
      title: id,
      summary: '',
      dateLabel: '',
      duration: const Duration(minutes: 30),
      listened: listened,
      published: published,
    );

/// 单集行整体合并了语义，按 TapIcon 的 label 找按钮。
Finder _tapIcon(String label) => find.byWidgetPredicate((w) => w is TapIcon && w.label == label);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('资料库排序', () {
    final a = showById('slow');
    final b = showById('bar');
    final c = showById('lib');
    final eps = [
      _ep('a1', a.id, published: DateTime(2026, 9, 1)),
      _ep('b1', b.id, published: DateTime(2026, 10, 1)),
      _ep('b2', b.id, listened: const Duration(minutes: 1)),
      _ep('c1', c.id),
      _ep('c2', c.id),
      _ep('c3', c.id),
    ];

    test('最近更新：按最新一集的日期，没有日期的排后面', () {
      expect(sortShows([a, b, c], eps, LibrarySort.recent).map((x) => x.id), ['bar', 'slow', 'lib']);
    });

    test('未听最多：按还没开始听的集数', () {
      expect(sortShows([a, b, c], eps, LibrarySort.unplayed).first.id, 'lib');
    });

    test('名称：按标题', () {
      final sorted = sortShows([a, b, c], eps, LibrarySort.title).map((x) => x.title).toList();
      expect(sorted, [...sorted]..sort());
    });

    test('选择记在本机', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c1 = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c1.dispose);
      c1.read(librarySortProvider.notifier).set(LibrarySort.title);
      final c2 = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c2.dispose);
      expect(c2.read(librarySortProvider), LibrarySort.title);
    });
  });

  group('Apple 接口：分类榜、单集搜索、主播搜索', () {
    test('分类榜 JSON：多条是数组，只有一条时是对象', () {
      const many = '{"feed":{"entry":[{"id":{"attributes":{"im:id":"5"}}},{"id":{"attributes":{"im:id":"7"}}}]}}';
      const one = '{"feed":{"entry":{"id":{"attributes":{"im:id":"5"}}}}}';
      expect(parseGenreChartIds(many), ['5', '7']);
      expect(parseGenreChartIds(one), ['5']);
      expect(parseGenreChartIds('{"feed":{}}'), isEmpty);
    });

    test('分类榜走旧接口并带上分类 id', () async {
      final urls = <Uri>[];
      final remote = Remote(MockClient((req) async {
        urls.add(req.url);
        if (req.url.path.contains('/rss/')) {
          return http.Response('{"feed":{"entry":[{"id":{"attributes":{"im:id":"5"}}}]}}', 200);
        }
        return http.Response(
            jsonEncode({
              'results': [
                {'collectionId': 5, 'collectionName': 'Tech Show', 'feedUrl': 'https://t.test/rss'},
              ],
            }),
            200);
      }));
      final r = await remote.topCharts(english: true, genre: 1318);
      expect(urls.first.path, '/us/rss/toppodcasts/limit=10/genre=1318/json');
      expect(r.single.title, 'Tech Show');
    });

    test('总榜先走旧版 iTunes RSS；它失败时改用新接口（applemarketingtools），都不走 rss.marketingtools.apple.com', () async {
      final hosts = <String>[];
      var legacyFails = false;
      final remote = Remote(MockClient((req) async {
        hosts.add(req.url.host + req.url.path);
        if (req.url.path.contains('/rss/toppodcasts')) {
          return legacyFails
              ? http.Response('error', 503)
              : http.Response('{"feed":{"entry":[{"id":{"attributes":{"im:id":"7"}}}]}}', 200);
        }
        if (req.url.host == 'rss.applemarketingtools.com') {
          return http.Response('{"feed":{"results":[{"id":"8"}]}}', 200);
        }
        final id = req.url.queryParameters['id'];
        return http.Response(
            jsonEncode({
              'results': [
                {'collectionId': int.parse(id!), 'collectionName': 'Show $id', 'feedUrl': 'https://f.test/$id'},
              ],
            }),
            200);
      }));
      expect((await remote.topCharts(english: true)).single.title, 'Show 7');
      expect(hosts.first, 'itunes.apple.com/us/rss/toppodcasts/limit=10/json');

      legacyFails = true;
      hosts.clear();
      expect((await remote.topCharts(english: true)).single.title, 'Show 8');
      expect(hosts.any((h) => h.startsWith('rss.marketingtools.apple.com')), isFalse);
    });

    test('单集搜索：解析标题、节目、日期、时长；没有 RSS 的跳过', () {
      final hits = parseItunesEpisodes(jsonEncode({
        'results': [
          {
            'trackName': 'Ep 1',
            'collectionName': 'Show',
            'feedUrl': 'https://s.test/rss',
            'releaseDate': '2026-10-02T15:00:00Z',
            'trackTimeMillis': 2690000,
          },
          {'trackName': 'No feed', 'collectionName': 'X'},
        ],
      }));
      expect(hits.single.title, 'Ep 1');
      expect(hits.single.showTitle, 'Show');
      expect(hits.single.published, DateTime.utc(2026, 10, 2, 15));
      expect(hits.single.duration.inMinutes, 44);
    });

    test('主播搜索带 attribute=authorTerm，普通搜索不带', () async {
      final queries = <Map<String, String>>[];
      final remote = Remote(MockClient((req) async {
        queries.add(req.url.queryParameters);
        return http.Response('{"results":[]}', 200);
      }));
      await remote.search('npr', english: true, byAuthor: true);
      await remote.search('npr', english: true);
      expect(queries[0]['attribute'], 'authorTerm');
      expect(queries[1].containsKey('attribute'), isFalse);
    });
  });

  group('首页分类筛选', () {
    Future<ProviderContainer> launch(String locale, FakeCatalog catalog) async {
      SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"onboarded": true, "locale": "$locale"}'});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        catalogProvider.overrideWithValue(catalog),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('中文：从示例节目按分类挑（「科技与社会」也算科技）', () async {
      final c = await launch('zh', FakeCatalog());
      final tech = await c.read(categoryShowsProvider(0).future);
      expect(tech.map((x) => x.id), containsAll(['slow', 'edge']));
      expect(tech.every((x) => x.category.contains('科技')), isTrue);
    });

    test('英文：取美区这个分类的榜单', () async {
      final catalog = FakeCatalog()
        ..genreCharts = {
          1303: [const SearchResult(itunesId: '9', title: 'Funny Show', author: 'A', feedUrl: 'https://f.test/rss')],
        };
      final c = await launch('en', catalog);
      final comedy = await c.read(categoryShowsProvider(5).future);
      expect(comedy.single.title, 'Funny Show');
    });
  });

  group('菜单', () {
    Future<ProviderContainer> pumpApp(WidgetTester tester) async {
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

    testWidgets('单集「更多」→ 标记为已听；「加入待播」进队列', (tester) async {
      final c = await pumpApp(tester);
      final GoRouter router = c.read(routerProvider);
      router.push('/show/edge');
      await tester.pumpAndSettle();
      // 单集列表是懒加载的，测试窗口小，先往下滑到出现第一行。
      for (var i = 0; i < 6 && find.byType(EpisodeRow).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
        await tester.pumpAndSettle();
      }

      final row = find.byType(EpisodeRow).first;
      // 整行露出来再点（测试窗口只有 800×600）。
      await tester.ensureVisible(find.descendant(of: row, matching: _tapIcon('加入待播')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: row, matching: _tapIcon('加入待播')));
      await tester.pumpAndSettle();
      expect(c.read(queueProvider), ['edge-1']);

      await tester.tap(find.descendant(of: row, matching: _tapIcon('更多')));
      await tester.pumpAndSettle();
      expect(find.text('查看节目'), findsNothing, reason: '已经在节目页，不放「查看节目」');
      await tester.tap(find.text('标记为已听'));
      await tester.pumpAndSettle();
      final e = c.read(episodesProvider).firstWhere((x) => x.id == 'edge-1');
      expect(e.done, isTrue);
    });

    testWidgets('节目「更多」→ 取消订阅', (tester) async {
      final c = await pumpApp(tester);
      expect(c.read(subscriptionsProvider), contains('lib'));
      final GoRouter router = c.read(routerProvider);
      router.push('/show/lib');
      await tester.pumpAndSettle();
      // 右上角节目的「更多」在页面最上层（单集行里也有「更多」）。
      await tester.tap(find.bySemanticsLabel('更多').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消订阅'));
      await tester.pumpAndSettle();
      expect(c.read(subscriptionsProvider), isNot(contains('lib')));
    });

    testWidgets('资料库排序面板：选「名称」后记住', (tester) async {
      final c = await pumpApp(tester);
      await tester.tap(find.text('资料库'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('排序'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('名称'));
      await tester.pumpAndSettle();
      expect(c.read(librarySortProvider), LibrarySort.title);
    });
  });
}
