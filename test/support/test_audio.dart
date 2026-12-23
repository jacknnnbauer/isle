import 'package:audio_service/audio_service.dart';

/// 测试用播放器：不出声，但像真播放器一样上报状态——开始播放后马上「就绪」，暂停后停下。
/// （BaseAudioHandler 什么都不报，界面会一直以为在缓冲、播放键上的转圈停不下来。）
class TestAudioHandler extends BaseAudioHandler {
  void _report({required bool playing}) =>
      playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.ready, playing: playing));

  @override
  Future<void> playMediaItem(MediaItem item) async {
    mediaItem.add(item);
    await seek(Duration(milliseconds: item.extras?['startMs'] as int? ?? 0));
    _report(playing: true);
  }

  @override
  Future<void> seek(Duration position) async =>
      playbackState.add(playbackState.value.copyWith(updatePosition: position));

  @override
  Future<void> play() async => _report(playing: true);

  @override
  Future<void> pause() async => _report(playing: false);
}
