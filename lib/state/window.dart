import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform.dart';

/// 电脑版窗口现在的样子。
class WindowStatus {
  const WindowStatus({this.maximized = false, this.mini = false});
  final bool maximized;

  /// 迷你小窗：只留播放控制，一直在其他窗口前面。
  final bool mini;

  WindowStatus copyWith({bool? maximized, bool? mini}) =>
      WindowStatus(maximized: maximized ?? this.maximized, mini: mini ?? this.mini);
}

/// 系统标题栏已去掉，拖动、最小化这些由界面发给 `windows/runner/flutter_window.cpp`。
class WindowController extends Notifier<WindowStatus> {
  static const channel = MethodChannel('isle/window');

  @override
  WindowStatus build() {
    if (isDesktop) {
      channel.setMethodCallHandler((call) async {
        if (call.method == 'maximized') state = state.copyWith(maximized: call.arguments as bool);
      });
      ref.onDispose(() => channel.setMethodCallHandler(null));
    }
    return const WindowStatus();
  }

  Future<void> _send(String method, [Object? arguments]) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // 测试里没有真窗口。
    }
  }

  /// 按住空白处开始拖窗口，之后由系统接手（包括贴边分屏）。
  void drag() => _send('drag');
  void minimize() => _send('minimize');
  void toggleMaximize() => _send('toggleMaximize');
  void close() => _send('close');

  bool _switching = false;

  /// 整个窗口渐隐或渐显。
  Future<void> _fade(double from, double to, int ms) async {
    final done = Completer<void>();
    final ticker = Ticker((t) {
      final v = (t.inMicroseconds / 1000 / ms).clamp(0.0, 1.0);
      _send('opacity', from + (to - from) * v);
      if (v == 1 && !done.isCompleted) done.complete();
    })
      ..start();
    await done.future;
    ticker.dispose();
  }

  /// 大小窗口切换：先渐隐，看不见时变大小，再渐显，免得看到窗口猛地一跳。
  Future<void> setMini(bool mini) async {
    if (mini == state.mini || _switching) return;
    _switching = true;
    final still = SchedulerBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    try {
      if (!still) await _fade(1, 0, 130);
      await _resize(mini);
      // 新大小的画面画好再露出来。
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      if (!still) await _fade(0, 1, 200);
    } finally {
      await _send('opacity', 1.0);
      _switching = false;
    }
  }

  /// 界面总是在窗口大的时候切换，小窗口里从不排整页内容。
  Future<void> _resize(bool mini) async {
    if (mini) {
      state = state.copyWith(mini: true);
      await WidgetsBinding.instance.endOfFrame;
      if (state.mini) await _send('setMini', true);
    } else {
      await _send('setMini', false);
      state = state.copyWith(mini: false);
    }
  }
}

final windowProvider = NotifierProvider<WindowController, WindowStatus>(WindowController.new);
