import 'dart:ffi';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// 鼠标滚轮一格是一大步，直接用会一跳一跳的。把这一步拆开，在接下来的十几帧里先快后慢地滚完。
class WheelSmoother {
  WheelSmoother(this.emit);

  /// 发出一小步滚动。
  final void Function(PointerScrollEvent event) emit;

  static const _tau = 0.06; // 秒，越大越滑
  PointerScrollEvent? _last;
  Offset _left = Offset.zero;

  bool get active => _left != Offset.zero;

  void add(PointerScrollEvent e) {
    // 马上往回滚时，丢掉还没滚完的部分。
    if (_left.dy * e.scrollDelta.dy < 0 || _left.dx * e.scrollDelta.dx < 0) _left = Offset.zero;
    _left += e.scrollDelta;
    _last = e;
  }

  /// 过了 [seconds] 秒，滚掉剩下的一部分；最后不到半个像素一次给完。
  void advance(double seconds) {
    final last = _last;
    if (!active || last == null) return;
    var step = _left * (1 - math.exp(-seconds / _tau));
    if ((_left - step).distance < 0.5) step = _left;
    _left -= step;
    emit(PointerScrollEvent(
      viewId: last.viewId,
      timeStamp: last.timeStamp,
      kind: last.kind,
      device: last.device,
      position: last.position,
      scrollDelta: step,
      embedderId: last.embedderId,
    ));
  }
}

/// 电脑版用的绑定：在最外面接住滚轮事件，所有列表都不用改；
/// 每次要画新的一帧就告诉 `windows/runner/frame_pacer.cpp`，让引擎准点醒来（否则有的电脑上只有 20 帧）。
class DesktopBinding extends WidgetsFlutterBinding {
  static void ensureInitialized() => DesktopBinding();

  late final void Function(bool inUse)? _frameRequested = () {
    const name = 'IsleFrameRequested';
    final exe = DynamicLibrary.process();
    return exe.providesSymbol(name) ? exe.lookupFunction<Void Function(Bool), void Function(bool)>(name) : null;
  }();

  @override
  void scheduleFrame() {
    super.scheduleFrame();
    // 在后台听的时候，波浪和花边不必画得那么勤，省电；窗口在前面（由那边判断），或者正在操作它，才全速。
    _frameRequested?.call(_sinceInput.elapsedMilliseconds < 1500);
  }

  final _sinceInput = Stopwatch()..start();

  late final _smoother = WheelSmoother(super.handlePointerEvent);
  Duration? _at;

  @override
  void handlePointerEvent(PointerEvent event) {
    _sinceInput.reset();
    if (event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.mouse ||
        platformDispatcher.accessibilityFeatures.disableAnimations) {
      return super.handlePointerEvent(event);
    }
    final idle = !_smoother.active;
    _smoother.add(event);
    if (idle) {
      _at = null;
      scheduleFrameCallback(_tick);
    }
  }

  void _tick(Duration now) {
    final before = _at;
    _at = now;
    _smoother.advance(before == null ? 1 / 60 : (now - before).inMicroseconds / 1e6);
    if (_smoother.active) scheduleFrameCallback(_tick);
  }
}
