import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/dock.dart';
import '../theme/tokens.dart';

/// 包住可滚动内容：向下浏览超过 40pt 时隐藏底栏，回滑即浮现；小于 6pt 的抖动忽略。
class ScrollHideDock extends ConsumerStatefulWidget {
  const ScrollHideDock({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ScrollHideDock> createState() => _ScrollHideDockState();
}

class _ScrollHideDockState extends ConsumerState<ScrollHideDock> {
  double _last = 0;

  @override
  void initState() {
    super.initState();
    // 进入新页面时底栏归位：上一页滑到一半隐藏了底栏，不能带到新页面。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(dockVisibleProvider.notifier).state = true;
    });
  }

  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final y = n.metrics.pixels;
    final dy = y - _last;
    if (dy.abs() < 6) return false;
    final visible = !(dy > 0 && y > 40);
    final ctrl = ref.read(dockVisibleProvider.notifier);
    if (ctrl.state != visible) ctrl.state = visible;
    _last = y;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: _onScroll,
      child: widget.child,
    );
  }
}

/// 跟随底栏显隐：隐藏时向上滑出并淡出，期间不响应点击。
class HideOnScroll extends ConsumerWidget {
  const HideOnScroll({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(dockVisibleProvider);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, -1.6),
        duration: Motion.dock,
        curve: Motion.curve,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: Motion.dock,
          curve: Motion.curve,
          child: child,
        ),
      ),
    );
  }
}
