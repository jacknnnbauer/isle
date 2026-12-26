import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'audio/audio_handler.dart';
import 'data/cover_cache.dart';
import 'download/downloader.dart';
import 'firebase_options.dart';
import 'platform.dart';
import 'desktop_binding.dart';
import 'state/discover.dart';
import 'state/downloads.dart';
import 'state/feeds.dart';
import 'state/storage.dart';
import 'sync/backend.dart';
import 'sync/firebase_backend.dart';
import 'sync/sync_service.dart';

Future<void> main() async {
  // 电脑版有自己的绑定：滚轮平滑滚动，动画准点出帧。
  isDesktop ? DesktopBinding.ensureInitialized() : WidgetsFlutterBinding.ensureInitialized();
  // 全面屏：内容延伸到状态栏与手势条下方，由各页面自行让出安全区。
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  ));
  // just_audio 本身没有 Windows 实现，桌面版换成 mpv 内核。
  if (Platform.isWindows) JustAudioMediaKit.ensureInitialized(linux: false);
  CachedNetworkImageProvider.defaultCacheManager = CoverCache();
  final prefs = await SharedPreferences.getInstance();
  final feedCache = await FeedCache.open(await getApplicationSupportDirectory());
  final audio = await AudioService.init(
    builder: PodcastAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'io.github.jacknnnbauer.isle.playback',
      androidNotificationChannelName: '播放',
      androidNotificationIcon: 'drawable/ic_stat_shengyu',
      // 与播放页的 -15 / +30 一致，通知栏和耳机的快退快进也用这两个间隔。
      rewindInterval: Duration(seconds: 15),
      fastForwardInterval: Duration(seconds: 30),
    ),
  );
  // 配置了 Firebase（flutterfire configure）就启用登录同步；没配置时以本机模式运行。
  AuthBackend auth = const UnavailableBackend();
  SyncBackend cloud = const UnavailableBackend();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final firebase = FirebaseBackend();
    auth = firebase;
    cloud = firebase;
  } on Object catch (e) {
    debugPrint('Firebase 未配置，以本机模式运行：$e');
  }
  // 后台下载：恢复 App 被挂起 / 被杀期间的任务。
  final downloader = await BackgroundDownloader.create();
  final container = ProviderContainer(overrides: [
    downloaderProvider.overrideWithValue(downloader),
    authBackendProvider.overrideWithValue(auth),
    syncBackendProvider.overrideWithValue(cloud),
    prefsProvider.overrideWithValue(prefs),
    feedCacheProvider.overrideWithValue(feedCache),
    audioHandlerProvider.overrideWithValue(audio),
  ]);
  runApp(UncontrolledProviderScope(container: container, child: const PodcastApp()));
  // 首页节目一有就提前取好最近几集，点开时不用等。
  container.listen(discoverProvider, fireImmediately: true, (_, d) {
    unawaited(container.read(feedsProvider.notifier).prefetch([...d.recommended, ...d.picks, ...d.charts]));
  });
  // 启动后在后台刷新已订阅的 RSS；断网时保留缓存，不打扰用户。
  unawaited(container.read(feedsProvider.notifier).refreshAll());
  // 开始接收下载进度（包括重启前就在下载的任务）。
  container.read(downloadsProvider);
  // 启动同步服务：已登录的话会在后台完整同步一次。
  container.read(syncProvider);
}
