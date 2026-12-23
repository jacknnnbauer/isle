import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/audio_handler.dart';
import '../data/models.dart';
import '../data/sample_data.dart';
import 'downloads.dart';
import 'library.dart';
import 'listen_log.dart';
import 'settings.dart';
import 'sleep_timer.dart';
import 'storage.dart';

const kSpeeds = [0.8, 1.0, 1.25, 1.5, 1.75, 2.0];

@immutable
class NowPlaying {
  const NowPlaying({
    this.episode,
    this.playing = false,
    this.speed = 1.0,
    this.boosting = false,
    this.position = Duration.zero,
    this.mediaDuration,
    this.buffering = false,
  });

  final Episode? episode;
  final bool playing;

  /// 正在载入 / 缓冲（网络慢时播放键上转圈，让人知道已经在加载了）。
  final bool buffering;
  final double speed;

  /// 长按播放键时的临时 2×。
  final bool boosting;
  final Duration position;

  /// 播放器读到的真实时长；载入前为 null，用单集元数据里的时长。
  final Duration? mediaDuration;

  Duration get duration => mediaDuration ?? episode?.duration ?? Duration.zero;

  double get effectiveSpeed => boosting ? 2.0 : speed;

  double get progress {
    final d = duration.inMilliseconds;
    if (d == 0) return 0;
    return (position.inMilliseconds / d).clamp(0.0, 1.0);
  }

  Duration get remaining => duration - position;

  int get chapterIndex {
    final chapters = episode?.chapters ?? const <Chapter>[];
    var idx = 0;
    for (var i = 0; i < chapters.length; i++) {
      if (position >= chapters[i].start) idx = i;
    }
    return idx;
  }

  NowPlaying copyWith({
    Episode? episode,
    bool? playing,
    double? speed,
    bool? boosting,
    Duration? position,
    Duration? mediaDuration,
    bool? buffering,
  }) {
    return NowPlaying(
      episode: episode ?? this.episode,
      playing: playing ?? this.playing,
      speed: speed ?? this.speed,
      boosting: boosting ?? this.boosting,
      position: position ?? this.position,
      mediaDuration: mediaDuration ?? this.mediaDuration,
      buffering: buffering ?? this.buffering,
    );
  }
}

/// 启动后提前载入「继续收听」那集。正式运行为 true；自动测试里默认关掉（会干扰对播放器调用的检查），
/// 专门的测试里再打开。
bool preloadLastEpisode = true;

/// 播放状态。内部通过 audio_service + just_audio（audio/audio_handler.dart）真实播放；
/// 对外方法与之前的模拟播放器保持一致。
class PlayerNotifier extends Notifier<NowPlaying> {
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _ticker;
  int _ticks = 0;

  /// 已载入播放器的单集 id；切换单集或首次播放时才重新载入。
  String? _loadedId;

  /// 启动后提前载入上次那集的定时器。
  Timer? _prepareTimer;

  /// 已处理过「播完」的单集 id：播完事件可能重复到达，只处理一次。
  String? _completedId;

  AudioHandler get _audio => ref.read(audioHandlerProvider);

  @override
  NowPlaying build() {
    ref.onDispose(() {
      _ticker?.cancel();
      _prepareTimer?.cancel();
      for (final s in _subs) {
        s.cancel();
      }
    });
    _subs
      ..add(_audio.playbackState.listen(_onPlaybackState))
      ..add(_audio.mediaItem.listen((item) {
        final d = item?.duration;
        if (_loadedId != null && item?.extras?['episodeId'] == _loadedId && d != null) {
          state = state.copyWith(mediaDuration: d);
        }
      }));
    // 「跳过静音」开关：启动时同步一次，之后随设置变化。
    ref.listen(
      settingsProvider.select((s) => s.trimSilence),
      (_, on) => _audio.customAction('setSkipSilence', {'enabled': on}),
      fireImmediately: true,
    );
    // 切到英文后示例节目不再显示：正在放的若是示例单集，就停下并收起播放圈（切回中文不自动恢复）。
    ref.listen(showSamplesProvider, (_, show) {
      final ep = state.episode;
      if (show || ep == null || !sampleEpisodes.any((e) => e.id == ep.id)) return;
      _saveProgress();
      _audio.stop();
      _loadedId = null;
      state = NowPlaying(speed: state.speed);
      _syncTicker();
    });
    // 恢复上次收听的单集与位置（进度已由 episodesProvider 合并）；首次安装在中文界面用示例单集，
    // 英文界面没有示例单集，就不显示播放圈。
    // 注意用 read 而不是 watch：进度每次保存都会更新列表，不能因此重建播放器。
    final episodes = ref.read(episodesProvider);
    final lastId = ref.read(prefsProvider).getString(StoreKeys.lastEpisode);
    final ep =
        episodes.where((e) => e.id == lastId).firstOrNull ?? episodes.where((e) => e.id == 'slow-128').firstOrNull;
    // 稍后在后台提前载入这一集（等首页先加载完，不和封面、榜单抢网络）。
    if (ep != null && preloadLastEpisode) {
      _prepareTimer = Timer(const Duration(seconds: 3), _prepareRestored);
    }
    return NowPlaying(
      episode: ep,
      position: ep?.listened ?? Duration.zero,
      speed: ref.read(settingsProvider).defaultSpeed,
    );
  }

  /// [from]：从指定位置开始（点章节时），不给就接着上次听到的地方。
  void play(Episode episode, {Duration? from}) {
    _saveProgress();
    // 调用方可能传入未合并进度的单集，这里统一取带本地进度的版本。
    final e = ref.read(episodesProvider).where((x) => x.id == episode.id).firstOrNull ?? episode;
    ref.read(prefsProvider).setString(StoreKeys.lastEpisode, e.id);
    ref.read(queueProvider.notifier).remove(e.id);
    state = NowPlaying(
      episode: e,
      playing: true,
      speed: state.speed,
      position: from ?? (e.done ? Duration.zero : e.listened),
    );
    _load();
  }

  void toggle() {
    if (state.episode == null) return;
    if (state.playing) {
      state = state.copyWith(playing: false);
      _audio.pause();
      _saveProgress();
    } else {
      // 已播完再按播放：从头开始。
      if (state.duration > Duration.zero && state.position >= state.duration - const Duration(seconds: 1)) {
        seek(Duration.zero);
      }
      state = state.copyWith(playing: true);
      _isLoaded ? _audio.play() : _load();
    }
    _syncTicker();
  }

  /// 暂停（已暂停时不做任何事）。睡眠定时到点时调用。
  void pause() {
    if (state.playing) toggle();
  }

  void cycleSpeed() {
    final i = kSpeeds.indexOf(state.speed);
    setSpeed(kSpeeds[(i + 1) % kSpeeds.length]);
  }

  void setSpeed(double s) {
    state = state.copyWith(speed: s);
    _audio.setSpeed(state.effectiveSpeed);
  }

  void startBoost() {
    state = state.copyWith(boosting: true, playing: true);
    if (_isLoaded) {
      _audio.setSpeed(2.0);
      _audio.play();
    } else {
      _load();
    }
    _syncTicker();
  }

  void endBoost() {
    state = state.copyWith(boosting: false);
    _audio.setSpeed(state.speed);
  }

  void skip(int seconds) => seek(state.position + Duration(seconds: seconds));

  void seek(Duration to) {
    final max = state.duration;
    final clamped = to < Duration.zero ? Duration.zero : (to > max ? max : to);
    state = state.copyWith(position: clamped);
    if (_isLoaded) _audio.seek(clamped);
    _saveProgress();
  }

  void seekFraction(double f) {
    seek(Duration(milliseconds: (state.duration.inMilliseconds * f).round()));
  }

  void jumpToChapter(int i) {
    final chapters = state.episode?.chapters ?? const <Chapter>[];
    if (i >= 0 && i < chapters.length) seek(chapters[i].start);
  }

  bool get _isLoaded => _loadedId != null && _loadedId == state.episode?.id;

  /// 把当前单集交给播放器，从 state.position 开始播放。
  void _load() {
    final e = state.episode;
    final local = e == null ? null : ref.read(downloadsProvider.notifier).localPath(e.id);
    if (e == null || (e.audioUrl == null && local == null)) {
      state = state.copyWith(playing: false);
      return;
    }
    _loadedId = e.id;
    _completedId = null;
    // 从头播放时按设置跳过片头；续播不受影响。
    final skip = ref.read(settingsProvider).skipIntroSeconds;
    if (state.position == Duration.zero && skip > 0) {
      state = state.copyWith(position: Duration(seconds: skip));
    }
    _audio.setSpeed(state.effectiveSpeed);
    state = state.copyWith(buffering: true);
    _audio.playMediaItem(_mediaItem(e, local));
    _syncTicker();
  }

  MediaItem _mediaItem(Episode e, String? local) {
    final show = showById(e.showId);
    return MediaItem(
      // 已下载就播本地文件，断网也能听。
      id: local != null ? Uri.file(local).toString() : e.audioUrl!,
      title: e.fullTitle,
      album: show.title,
      artist: show.author,
      artUri: show.imageUrl == null ? null : Uri.tryParse(show.imageUrl!),
      duration: e.duration,
      extras: {'episodeId': e.id, 'startMs': state.position.inMilliseconds},
    );
  }

  /// 启动后提前把上次听的那集载入播放器（不出声），点播放时立刻开始，不用再等网络。
  void _prepareRestored() {
    final e = state.episode;
    if (!preloadLastEpisode || e == null || state.playing || _isLoaded) return;
    final local = ref.read(downloadsProvider.notifier).localPath(e.id);
    if (e.audioUrl == null && local == null) return;
    _loadedId = e.id;
    _completedId = null;
    _audio.setSpeed(state.effectiveSpeed);
    final item = _mediaItem(e, local);
    _audio.customAction('prepare', {
      'id': item.id,
      'title': item.title,
      'album': item.album,
      'artist': item.artist,
      'artUri': item.artUri?.toString(),
      'durationMs': e.duration.inMilliseconds,
      'episodeId': e.id,
      'startMs': state.position.inMilliseconds,
    });
  }

  void _onPlaybackState(PlaybackState ps) {
    if (!_isLoaded) return;
    switch (ps.processingState) {
      case AudioProcessingState.completed:
        state = state.copyWith(playing: false, position: state.duration);
        _saveProgress();
        _onCompleted();
      case AudioProcessingState.error:
        state = state.copyWith(playing: false, buffering: false);
      case AudioProcessingState.idle:
        break;
      // 载入 / 缓冲时保持乐观的 playing，避免播放键来回闪；播放键上转圈。
      case AudioProcessingState.loading || AudioProcessingState.buffering:
        state = state.copyWith(position: ps.position, buffering: true);
      case AudioProcessingState.ready:
        state = state.copyWith(playing: ps.playing, position: ps.position, buffering: false);
    }
    _syncTicker();
  }

  /// 一集播完：设了「本集结束」就停；待播队列里有就放队列的（这是用户明确排的，不看「连续播放」开关）；
  /// 否则按「连续播放」接着放同一节目的下一集（列表里更早发布的那集）。
  void _onCompleted() {
    final e = state.episode;
    if (e == null || _completedId == e.id) return;
    _completedId = e.id;
    if (ref.read(sleepTimerProvider.notifier).consumeEndOfEpisode()) return;
    final queued = ref.read(queueProvider.notifier).takeNext(ref.read(episodesProvider));
    if (queued != null) {
      scheduleMicrotask(() => play(queued));
      return;
    }
    if (!ref.read(settingsProvider).autoplay) return;
    final list = ref.read(episodesProvider).ofShow(e.showId);
    final i = list.indexWhere((x) => x.id == e.id);
    final next = list.skip(i + 1).where((x) => x.audioUrl != null).firstOrNull;
    // 不在播放器回调里直接切歌，放到下一个微任务里。
    if (next != null) scheduleMicrotask(() => play(next));
  }

  void _saveProgress() {
    final e = state.episode;
    if (e == null) return;
    // 没有记录且位置没动过（只是显示过、没听），不写入，免得出现在历史里。
    if (!ref.read(progressProvider).containsKey(e.id) && state.position == e.listened) return;
    ref.read(progressProvider.notifier).save(e.id, state.position);
  }

  /// 播放中每 500ms 从播放器取一次位置（audio_service 的 position 会按速度推算）。
  void _syncTicker() {
    if (state.playing && _isLoaded) {
      _ticker ??= Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!_isLoaded) return;
        state = state.copyWith(position: _audio.playbackState.value.position);
        // 记进收听日志（缓冲时不算），给「收听回顾」用。
        final e = state.episode;
        final log = ref.read(listenLogProvider.notifier);
        if (e != null && state.playing && !state.buffering) log.add(e, 0.5, state.effectiveSpeed);
        // 每 5 秒存一次进度，异常退出时最多丢 5 秒；日志每 30 秒写一次。
        if (++_ticks % 10 == 0) _saveProgress();
        if (_ticks % 60 == 0) log.flush();
      });
    } else {
      if (_ticker != null) ref.read(listenLogProvider.notifier).flush();
      _ticker?.cancel();
      _ticker = null;
    }
  }
}

final playerProvider = NotifierProvider<PlayerNotifier, NowPlaying>(PlayerNotifier.new);

String formatClock(Duration d) {
  final neg = d.isNegative;
  final a = d.abs();
  final h = a.inHours;
  final m = a.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = a.inSeconds.remainder(60).toString().padLeft(2, '0');
  final body = h > 0 ? '$h:$m:$s' : '$m:$s';
  return neg ? '-$body' : body;
}
