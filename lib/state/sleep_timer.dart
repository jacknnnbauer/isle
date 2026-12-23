import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player.dart';

/// 睡眠定时：关 / N 分钟后暂停 / 本集结束时停。
@immutable
class SleepTimer {
  const SleepTimer({this.minutes, this.endOfEpisode = false, this.endsAt});

  /// 定时分钟数；null 表示没有按时间定时。
  final int? minutes;

  /// 本集播完就停（并且不连续播放下一集）。
  final bool endOfEpisode;
  final DateTime? endsAt;

  bool get active => minutes != null || endOfEpisode;

  /// 剩余分钟（向上取整，至少 1）；没有按时间定时为 null。
  int? remainingMinutes(DateTime now) {
    final end = endsAt;
    if (end == null) return null;
    final left = end.difference(now);
    return left.isNegative ? 0 : (left.inSeconds / 60).ceil().clamp(1, 1 << 30);
  }
}

class SleepTimerNotifier extends Notifier<SleepTimer> {
  static const options = [15, 30, 45, 60];

  Timer? _fire;
  Timer? _tick;

  @override
  SleepTimer build() {
    ref.onDispose(_cancel);
    return const SleepTimer();
  }

  /// 关 → 15 → 30 → 45 → 60 分钟 → 本集结束 → 关。
  void cycle() {
    final s = state;
    if (s.endOfEpisode) return off();
    if (s.minutes == null) return _start(options.first);
    final i = options.indexOf(s.minutes!);
    if (i + 1 < options.length) return _start(options[i + 1]);
    _cancel();
    state = const SleepTimer(endOfEpisode: true);
  }

  /// 直接设成 N 分钟（简洁模式播放页的菜单用）。
  void start(int minutes) => _start(minutes);

  void endOfEpisode() {
    _cancel();
    state = const SleepTimer(endOfEpisode: true);
  }

  void off() {
    _cancel();
    state = const SleepTimer();
  }

  /// 播放器在一集播完时调用：如果设了「本集结束」，就此停下并返回 true（不再连续播放）。
  bool consumeEndOfEpisode() {
    if (!state.endOfEpisode) return false;
    off();
    return true;
  }

  void _start(int minutes) {
    _cancel();
    final endsAt = DateTime.now().add(Duration(minutes: minutes));
    state = SleepTimer(minutes: minutes, endsAt: endsAt);
    _fire = Timer(Duration(minutes: minutes), () {
      ref.read(playerProvider.notifier).pause();
      off();
    });
    // 每 30 秒刷新一次，让按钮上的剩余分钟数跟着变。
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      state = SleepTimer(minutes: state.minutes, endsAt: state.endsAt);
    });
  }

  void _cancel() {
    _fire?.cancel();
    _tick?.cancel();
    _fire = null;
    _tick = null;
  }
}

final sleepTimerProvider = NotifierProvider<SleepTimerNotifier, SleepTimer>(SleepTimerNotifier.new);
