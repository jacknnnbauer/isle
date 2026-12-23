import 'package:audio_service/audio_service.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:podcast_app/audio/audio_handler.dart';
import 'package:podcast_app/data/sample_data.dart';
import 'package:podcast_app/state/feeds.dart';
import 'package:podcast_app/state/library.dart';
import 'package:podcast_app/state/player.dart';
import 'package:podcast_app/state/settings.dart';
import 'package:podcast_app/state/sleep_timer.dart';
import 'package:podcast_app/state/storage.dart';

/// 记录 PlayerNotifier 发给播放器的调用，不真正出声。
class _FakeAudio extends BaseAudioHandler {
  final calls = <String>[];
  MediaItem? loaded;

  @override
  Future<void> playMediaItem(MediaItem item) async {
    loaded = item;
    calls.add('load');
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> seek(Duration position) async => calls.add('seek ${position.inSeconds}');

  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');

  /// 自定义指令单独记录，不影响上面按顺序比较的 calls。
  final actions = <String>[];

  /// 最近一次自定义指令带的参数（检查「提前载入」的起播位置）。
  Map<String, dynamic>? lastExtras;

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    lastExtras = extras;
    actions.add('$name ${extras?['enabled']}');
  }

  /// 模拟播放器报告「这一集播完了」。
  void complete() => playbackState.add(PlaybackState(processingState: AudioProcessingState.completed));
}

void main() {
  late _FakeAudio audio;
  late ProviderContainer container;
  PlayerNotifier player() => container.read(playerProvider.notifier);
  NowPlaying state() => container.read(playerProvider);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    audio = _FakeAudio();
    container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      audioHandlerProvider.overrideWithValue(audio),
    ]);
  });
  tearDown(() => container.dispose());

  test('初始倍速取设置里的默认倍速（1×），且不自动播放', () {
    expect(state().speed, 1.0);
    expect(state().playing, isFalse);
    expect(audio.calls, isEmpty);
  });

  test('首次点播放：从已听位置载入并播放', () {
    player().toggle();
    final ep = sampleEpisodes[1];
    expect(state().playing, isTrue);
    expect(audio.loaded?.id, ep.audioUrl);
    expect(audio.loaded?.extras?['startMs'], ep.listened.inMilliseconds);
    expect(audio.calls, ['speed 1.0', 'load']);
  });

  test('已载入后暂停 / 继续不重新载入', () {
    player()
      ..toggle()
      ..toggle()
      ..toggle();
    expect(audio.calls.where((c) => c == 'load'), hasLength(1));
    expect(audio.calls.sublist(2), ['pause', 'play']);
  });

  test('长按临时 2×，松开恢复原倍速', () {
    player()
      ..toggle()
      ..startBoost();
    expect(state().effectiveSpeed, 2.0);
    expect(audio.calls, contains('speed 2.0'));
    player().endBoost();
    expect(state().boosting, isFalse);
    expect(audio.calls.last, 'speed 1.0');
  });

  test('快进 30 秒同步到播放器，且不超过总时长', () {
    player()
      ..toggle()
      ..skip(30);
    final expected = sampleEpisodes[1].listened + const Duration(seconds: 30);
    expect(state().position, expected);
    expect(audio.calls.last, 'seek ${expected.inSeconds}');
    player().seek(const Duration(hours: 9));
    expect(state().position, state().duration);
  });

  test('未载入时拖动进度只改状态，播放时从新位置开始', () {
    player().seek(const Duration(minutes: 1));
    expect(audio.calls, isEmpty);
    player().toggle();
    expect(audio.loaded?.extras?['startMs'], const Duration(minutes: 1).inMilliseconds);
  });

  test('播完后再按播放从头开始', () {
    player()
      ..toggle()
      ..seek(const Duration(hours: 9))
      ..toggle() // 暂停
      ..toggle(); // 再播放
    expect(state().position, Duration.zero);
    expect(audio.calls.sublist(audio.calls.length - 2), ['seek 0', 'play']);
  });

  test('切换到另一集会重新载入', () {
    player()
      ..toggle()
      ..play(sampleEpisodes[0]);
    expect(audio.calls.where((c) => c == 'load'), hasLength(2));
    expect(audio.loaded?.extras?['episodeId'], sampleEpisodes[0].id);
  });

  group('连续播放 / 睡眠定时 / 跳过片头 / 跳过静音', () {
    // 示例数据里「慢变量」的单集按 E129、E128、E127、E126 排列；默认正在听 E128。
    Future<void> completeCurrent() async {
      audio.complete();
      await Future<void>.delayed(Duration.zero); // 等播放状态流送达
      await Future<void>.delayed(Duration.zero); // 等切换下一集的微任务
    }

    test('连续播放开：播完接着放同一节目的下一集（更早的一集）', () async {
      player().toggle();
      await completeCurrent();
      expect(state().episode?.id, 'slow-127');
      expect(audio.loaded?.extras?['episodeId'], 'slow-127');
    });

    test('连续播放关：播完就停', () async {
      container.read(settingsProvider.notifier).setAutoplay(false);
      player().toggle();
      await completeCurrent();
      expect(state().episode?.id, 'slow-128');
      expect(state().playing, isFalse);
    });

    test('待播队列优先：播完先放队列里的，放过的移出队列；队列空了再按连续播放', () async {
      final queue = container.read(queueProvider.notifier);
      queue.add('edge-1');
      queue.add('bar-1');
      player().toggle();
      await completeCurrent();
      expect(state().episode?.id, 'edge-1');
      expect(container.read(queueProvider), ['bar-1']);
      await completeCurrent();
      expect(state().episode?.id, 'bar-1');
      expect(container.read(queueProvider), isEmpty);
    });

    test('待播队列不受「连续播放」开关影响（是用户明确排的）', () async {
      container.read(settingsProvider.notifier).setAutoplay(false);
      container.read(queueProvider.notifier).add('edge-1');
      player().toggle();
      await completeCurrent();
      expect(state().episode?.id, 'edge-1');
    });

    test('手动播放队列里的单集，会把它移出队列；找不到的单集被跳过', () async {
      final queue = container.read(queueProvider.notifier);
      queue.add('gone-1');
      queue.add('edge-1');
      queue.add('bar-1');
      player().play(sampleEpisodes.firstWhere((e) => e.id == 'edge-1'));
      expect(container.read(queueProvider), ['gone-1', 'bar-1']);
      await completeCurrent();
      expect(state().episode?.id, 'bar-1');
      expect(container.read(queueProvider), isEmpty);
    });

    test('睡眠定时「本集结束」：播完就停、不连续播放，定时自动关闭', () async {
      final sleep = container.read(sleepTimerProvider.notifier);
      for (var i = 0; i < 5; i++) {
        sleep.cycle(); // 15 → 30 → 45 → 60 → 本集结束
      }
      expect(container.read(sleepTimerProvider).endOfEpisode, isTrue);
      player().toggle();
      await completeCurrent();
      expect(state().episode?.id, 'slow-128');
      expect(container.read(sleepTimerProvider).active, isFalse);
    });

    test('睡眠定时 15 分钟：到点暂停，定时自动关闭', () {
      fakeAsync((async) {
        player().toggle();
        container.read(sleepTimerProvider.notifier).cycle();
        expect(container.read(sleepTimerProvider).remainingMinutes(DateTime.now()), 15);
        async.elapse(const Duration(minutes: 14));
        expect(state().playing, isTrue);
        async.elapse(const Duration(minutes: 1, seconds: 1));
        expect(state().playing, isFalse);
        expect(audio.calls.last, 'pause');
        expect(container.read(sleepTimerProvider).active, isFalse);
      });
    });

    test('睡眠定时循环一圈回到关闭', () {
      final sleep = container.read(sleepTimerProvider.notifier);
      for (var i = 0; i < 6; i++) {
        sleep.cycle();
      }
      expect(container.read(sleepTimerProvider).active, isFalse);
    });

    test('跳过片头：只在从头播放时生效，续播不受影响', () {
      container.read(settingsProvider.notifier).cycleSkipIntro(); // 15 秒
      player().play(sampleEpisodes[0]); // E129，没听过，从头播
      expect(audio.loaded?.extras?['startMs'], 15000);

      player().play(sampleEpisodes[1]); // E128，有进度，续播
      expect(audio.loaded?.extras?['startMs'], sampleEpisodes[1].listened.inMilliseconds);
    });

    test('跳过静音：启动时同步一次，开关变化时再同步', () {
      container.read(playerProvider);
      expect(audio.actions, ['setSkipSilence false']);
      container.read(settingsProvider.notifier).setTrimSilence(true);
      expect(audio.actions.last, 'setSkipSilence true');
    });
  });

  group('示例节目只在中文界面', () {
    test('英文界面没有示例节目和单集；首次安装不预载单集（播放圈不显示）', () async {
      SharedPreferences.setMockInitialValues({StoreKeys.settings: '{"locale": "en"}'});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(_FakeAudio()),
      ]);
      addTearDown(c.dispose);
      expect(c.read(showsProvider), isEmpty);
      expect(c.read(episodesProvider), isEmpty);
      expect(c.read(recentSearchesProvider), isEmpty);
      expect(c.read(playerProvider).episode, isNull);
      c.read(playerProvider.notifier).toggle(); // 没有单集时按播放什么也不做，不报错
    });

    test('正在放示例单集时切到英文：停下并收起；切回中文不自动恢复', () {
      player().toggle();
      expect(state().playing, isTrue);
      container.read(settingsProvider.notifier).setLocale(const Locale('en'));
      expect(state().episode, isNull);
      expect(state().playing, isFalse);
      expect(container.read(showsProvider), isEmpty);

      container.read(settingsProvider.notifier).setLocale(const Locale('zh'));
      expect(state().episode, isNull);
      expect(container.read(showsProvider), isNotEmpty);
    });
  });

  group('点播放更快', () {
    test('启动约 3 秒后提前载入上次那集（从续播位置），之后点播放直接播，不再重新载入', () {
      fakeAsync((async) {
        preloadLastEpisode = true;
        try {
          final c = ProviderContainer(overrides: [
            prefsProvider.overrideWithValue(container.read(prefsProvider)),
            audioHandlerProvider.overrideWithValue(audio),
          ]);
          final restored = c.read(playerProvider).episode!;
          async.elapse(const Duration(seconds: 2));
          expect(audio.actions.where((a) => a.startsWith('prepare')), isEmpty, reason: '先让首页加载');
          async.elapse(const Duration(seconds: 2));
          expect(audio.actions.where((a) => a.startsWith('prepare')), hasLength(1));
          expect(audio.lastExtras?['episodeId'], restored.id);
          expect(audio.lastExtras?['startMs'], restored.listened.inMilliseconds, reason: '直接从续播位置载入');

          c.read(playerProvider.notifier).toggle();
          async.flushMicrotasks();
          expect(audio.calls, contains('play'));
          expect(audio.calls, isNot(contains('load')), reason: '已经提前载入过，不再走一遍网络');
          c.dispose();
        } finally {
          preloadLastEpisode = false;
        }
      });
    });

    test('载入 / 缓冲时 buffering 为真（播放键转圈），就绪后为假', () async {
      player().toggle();
      expect(state().buffering, isTrue);
      audio.playbackState.add(PlaybackState(processingState: AudioProcessingState.buffering, playing: true));
      await Future<void>.delayed(Duration.zero);
      expect(state().buffering, isTrue);
      audio.playbackState.add(PlaybackState(processingState: AudioProcessingState.ready, playing: true));
      await Future<void>.delayed(Duration.zero);
      expect(state().buffering, isFalse);
      expect(state().playing, isTrue);
    });
  });
}
