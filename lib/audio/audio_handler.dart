import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// 后台播放：just_audio 负责实际播放，audio_service 负责通知栏、锁屏和耳机按键。
/// 界面不直接用它，而是通过 `PlayerNotifier`（state/player.dart）。
class PodcastAudioHandler extends BaseAudioHandler with SeekHandler {
  PodcastAudioHandler() {
    _player.playbackEventStream.listen((_) => _broadcast(), onError: (Object e, StackTrace _) => _broadcastError(e));
    _player.playingStream.listen((_) => _broadcast());
    _player.durationStream.listen((d) {
      final item = mediaItem.value;
      if (item != null && d != null && item.duration != d) mediaItem.add(item.copyWith(duration: d));
    });
  }

  /// 起播缓冲：安卓播放器（ExoPlayer）默认要缓冲够 2.5 秒才出声，点播放到出声要等好几秒；
  /// 改成 0.5 秒就开始播。中途卡顿后的恢复仍等 2 秒，避免弱网下反复卡。
  final _player = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        bufferForPlaybackDuration: Duration(milliseconds: 500),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
      ),
    ),
  );

  /// 已经提前载入（[prepare]）、还没开始播的单集地址。
  String? _preparedUri;

  /// 载入并开始播放。`extras['startMs']` 为起播位置（毫秒），用于续播。
  @override
  Future<void> playMediaItem(MediaItem item) async {
    mediaItem.add(item);
    try {
      // 提前载入过同一集（「继续收听」那集）：直接播，不再走一遍网络。
      if (_preparedUri != item.id) await _setSource(item);
      _preparedUri = null;
      await _player.play();
    } catch (e) {
      _broadcastError(e);
    }
  }

  /// 只载入不播放：App 启动后把上次听的那集先准备好，点播放时立刻出声。
  Future<void> _prepare(MediaItem item) async {
    mediaItem.add(item);
    try {
      await _setSource(item);
      _preparedUri = item.id;
    } catch (e) {
      _preparedUri = null;
    }
  }

  /// 直接从续播位置载入（以前先从头载入再跳过去，续播要多等一轮请求和缓冲）。
  Future<void> _setSource(MediaItem item) async {
    final start = Duration(milliseconds: (item.extras?['startMs'] as int?) ?? 0);
    final duration = await _player.setAudioSource(AudioSource.uri(Uri.parse(item.id)), initialPosition: start);
    // RSS 里的时长常和实际音频对不上：续播点超出实际长度时从头播。
    if (duration != null && start >= duration - const Duration(seconds: 2)) {
      await _player.seek(Duration.zero);
    }
  }

  /// 提前载入失败（比如当时断网）时音源是空的：点播放就当场重新载入。
  @override
  Future<void> play() async {
    final item = mediaItem.value;
    if (_player.processingState == ProcessingState.idle && item != null) {
      try {
        await _setSource(item);
      } catch (e) {
        _broadcastError(e);
        return;
      }
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  /// 自定义指令。setSkipSilence：跳过静音片段（just_audio 目前只在 Android 上支持）。
  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'prepare' && extras != null) {
      return _prepare(MediaItem(
        id: extras['id'] as String,
        title: extras['title'] as String? ?? '',
        album: extras['album'] as String?,
        artist: extras['artist'] as String?,
        artUri: (extras['artUri'] as String?) == null ? null : Uri.tryParse(extras['artUri'] as String),
        duration: Duration(milliseconds: extras['durationMs'] as int? ?? 0),
        extras: {'episodeId': extras['episodeId'], 'startMs': extras['startMs']},
      ));
    }
    if (name == 'setSkipSilence') {
      try {
        await _player.setSkipSilenceEnabled(extras?['enabled'] == true);
      } on UnimplementedError {
        // 平台不支持：开关不起作用，但不影响播放。
      }
    }
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  void _broadcast() {
    final playing = _player.playing;
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.rewind,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.fastForward,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: switch (_player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
    ));
  }

  void _broadcastError(Object e) {
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.error,
      playing: false,
      errorMessage: e.toString(),
    ));
  }
}

/// 由 main() 里 `AudioService.init` 创建后 override；测试里换成不出声的 `BaseAudioHandler`。
final audioHandlerProvider = Provider<AudioHandler>(
  (ref) => throw UnimplementedError('audioHandlerProvider 需要在 ProviderScope 里 override'),
);
