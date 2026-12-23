import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_audio.dart';
import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/remote.dart';
import 'package:podcast_app/data/rss.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/storage.dart';
import 'package:podcast_app/sync/backend.dart';
import 'package:podcast_app/sync/sync_service.dart';

import 'support/fakes.dart';

String _rss(String title) => '''<?xml version="1.0"?><rss version="2.0"><channel><title>$title</title>
<item><title>$title 第1集</title><guid>$title-1</guid><pubDate>Mon, 01 Sep 2025 08:00:00 GMT</pubDate>
<enclosure url="https://cdn.test/$title-1.mp3"/></item></channel></rss>''';

const _feedA = 'https://a.test/rss';
final _server = {_feedA: _rss('甲节目'), 'https://b.test/rss': _rss('乙节目')};

/// 一台设备：独立的本地存储、独立的登录状态，共用同一个云端。
class Device {
  Device._(this.c, this.auth);
  final ProviderContainer c;
  final FakeAuth auth;

  static Future<Device> create(FakeCloud cloud) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // 每台设备的 SharedPreferences 必须互相独立：mock 是全局单例，所以这里拷一份内存实现。
    final auth = FakeAuth();
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(_IsolatedPrefs(prefs)),
      feedCacheProvider.overrideWithValue(FeedCache.memory()),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
      remoteProvider.overrideWithValue(Remote(MockClient((req) async {
        final body = _server[req.url.toString()];
        return body == null ? http.Response('', 404) : http.Response.bytes(utf8.encode(body), 200);
      }))),
      authBackendProvider.overrideWithValue(auth),
      syncBackendProvider.overrideWithValue(cloud),
    ]);
    c.read(syncProvider); // 启动同步服务（App 里由「我的」页 watch 启动）
    return Device._(c, auth);
  }

  Future<void> signIn() async {
    await c.read(syncProvider.notifier).signInWithGoogle();
    await c.read(syncProvider.notifier).syncNow();
  }

  Set<String> get subs => c.read(subscriptionsProvider);
  Map<String, ListenRecord> get progress => c.read(progressProvider);
}

void main() {
  late FakeCloud cloud;
  setUp(() => cloud = FakeCloud());

  test('A 订阅并收听 → 登录后上传；B 登录后拿到订阅、节目单集和进度', () async {
    final a = await Device.create(cloud);
    addTearDown(a.c.dispose);
    final show = await a.c.read(feedsProvider.notifier).subscribe(_feedA);
    final ep = a.c.read(episodesProvider).ofShow(show.id).first;
    a.c.read(progressProvider.notifier).save(ep.id, const Duration(minutes: 7));
    await a.signIn();

    expect(cloud.subs['u1']![show.id]!.on, isTrue);
    expect(cloud.progress['u1']![ep.id]!.position, const Duration(minutes: 7));

    final b = await Device.create(cloud);
    addTearDown(b.c.dispose);
    await b.signIn();
    expect(b.subs, contains(show.id));
    expect(b.c.read(feedsProvider).keys, contains(show.id), reason: '同步后应抓取 RSS，单集才有内容');
    expect(b.c.read(episodesProvider).ofShow(show.id).first.listened, const Duration(minutes: 7));
  });

  test('B 取消订阅 → A 同步后也取消（不会被加回来）', () async {
    final a = await Device.create(cloud);
    final b = await Device.create(cloud);
    addTearDown(a.c.dispose);
    addTearDown(b.c.dispose);
    final show = await a.c.read(feedsProvider.notifier).subscribe(_feedA);
    await a.signIn();
    await b.signIn();
    expect(b.subs, contains(show.id));

    await Future<void>.delayed(const Duration(milliseconds: 5)); // 保证 B 的改动时间更晚
    b.c.read(subscriptionsProvider.notifier).toggle(show.id);
    await b.c.read(syncProvider.notifier).flush();
    await a.c.read(syncProvider.notifier).syncNow();

    expect(b.subs, isNot(contains(show.id)));
    expect(a.subs, isNot(contains(show.id)));
  });

  test('同一集两边都听过：取时间较新的进度', () async {
    final a = await Device.create(cloud);
    final b = await Device.create(cloud);
    addTearDown(a.c.dispose);
    addTearDown(b.c.dispose);
    final t = DateTime(2026, 10, 4, 10);
    a.c.read(progressProvider.notifier).save('ep-x', const Duration(minutes: 3), at: t);
    b.c.read(progressProvider.notifier).save('ep-x', const Duration(minutes: 9), at: t.add(const Duration(hours: 1)));
    await a.signIn();
    await b.signIn();
    await a.c.read(syncProvider.notifier).syncNow();

    expect(a.progress['ep-x']!.position, const Duration(minutes: 9));
    expect(b.progress['ep-x']!.position, const Duration(minutes: 9));
    expect(cloud.progress['u1']!['ep-x']!.position, const Duration(minutes: 9));
  });

  // 回归：曾按收听时间增量拉取，离线设备晚上传的旧记录会被其他设备永远漏掉。
  test('离线设备晚上传的旧进度，已经同步过的设备也能拿到', () async {
    final a = await Device.create(cloud);
    final b = await Device.create(cloud);
    addTearDown(a.c.dispose);
    addTearDown(b.c.dispose);
    await a.signIn(); // A 先同步，记下游标

    // B 一年前（离线时）听过的进度，现在才上传：收听时间远早于 A 的上次同步
    b.c.read(progressProvider.notifier).save('ep-old', const Duration(minutes: 5), at: DateTime(2025, 1, 1));
    await b.signIn();

    await a.c.read(syncProvider.notifier).syncNow();
    expect(a.progress['ep-old']?.position, const Duration(minutes: 5));
  });

  test('未登录时的改动，下次登录时推上去', () async {
    final a = await Device.create(cloud);
    addTearDown(a.c.dispose);
    await a.signIn();
    await a.c.read(syncProvider.notifier).signOut();
    a.c.read(progressProvider.notifier).save('ep-y', const Duration(minutes: 4));
    expect(cloud.progress['u1']?['ep-y'], isNull);

    await a.signIn();
    expect(cloud.progress['u1']!['ep-y']!.position, const Duration(minutes: 4));
  });

  test('登录后本地改动会推送；从云端合并下来的不会被推回去', () async {
    final a = await Device.create(cloud);
    final b = await Device.create(cloud);
    addTearDown(a.c.dispose);
    addTearDown(b.c.dispose);
    a.c.read(progressProvider.notifier).save('ep-z', const Duration(minutes: 1));
    await a.signIn();
    await b.signIn();

    final before = cloud.pushes;
    await b.c.read(syncProvider.notifier).flush();
    expect(cloud.pushes, before, reason: 'B 从云端合并下来的进度不应被当成新改动');

    b.c.read(progressProvider.notifier).save('ep-z', const Duration(minutes: 2));
    await b.c.read(syncProvider.notifier).flush();
    expect(cloud.progress['u1']!['ep-z']!.position, const Duration(minutes: 2));
  });

  test('示例节目不参与同步', () async {
    final a = await Device.create(cloud);
    addTearDown(a.c.dispose);
    a.c.read(subscriptionsProvider.notifier).toggle('bar'); // 示例节目「商业小酒馆」
    await a.signIn();
    expect(cloud.subs['u1'] ?? const {}, isEmpty);
  });

  test('没配置 Firebase：登录报「未开通」，同步状态保持未登录', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
      audioHandlerProvider.overrideWithValue(TestAudioHandler()),
    ]);
    addTearDown(c.dispose);
    expect(c.read(syncProvider.notifier).available, isFalse);
    await expectLater(c.read(syncProvider.notifier).signInWithGoogle(), throwsA(isA<SignInUnavailable>()));
    expect(c.read(syncProvider).status, SyncStatus.signedOut);
    expect(showIdFor(_feedA), startsWith('rss-'));
  });
}

/// SharedPreferences 的 mock 是全局单例，两台「设备」会共用同一份数据。
/// 这里包一层：读写都走自己的内存表，互不影响。
class _IsolatedPrefs implements SharedPreferences {
  _IsolatedPrefs(this._base);
  final SharedPreferences _base;
  final _data = <String, Object>{};

  @override
  String? getString(String key) => _data[key] as String?;
  @override
  List<String>? getStringList(String key) => (_data[key] as List?)?.cast<String>();
  @override
  int? getInt(String key) => _data[key] as int?;
  @override
  Future<bool> setString(String key, String value) async => (_data[key] = value) == value;
  @override
  Future<bool> setStringList(String key, List<String> value) async {
    _data[key] = [...value];
    return true;
  }

  @override
  Future<bool> setInt(String key, int value) async => (_data[key] = value) == value;

  @override
  dynamic noSuchMethod(Invocation invocation) => Function.apply(
        (_base as dynamic).noSuchMethod,
        [invocation],
      );
}
