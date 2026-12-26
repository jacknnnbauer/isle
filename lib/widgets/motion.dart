import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/tokens.dart';

/// 内容换成另一个（[id] 变了）时：新的从下面浮上来，旧的淡出。封面用 [scale]，改成从小放大。
class Swap extends StatelessWidget {
  const Swap({super.key, required this.id, required this.child, this.scale = false});
  final Object id;
  final Widget child;
  final bool scale;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
        reverseDuration: const Duration(milliseconds: 160),
        switchInCurve: Motion.curve,
        switchOutCurve: Curves.easeOut,
        layoutBuilder: (current, previous) => Stack(
          alignment: scale ? Alignment.center : AlignmentDirectional.topStart,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: scale
              ? ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(animation), child: child)
              : AnimatedBuilder(
                  animation: animation,
                  child: child,
                  builder: (_, child) =>
                      Transform.translate(offset: Offset(0, 12 * (1 - animation.value)), child: child),
                ),
        ),
        child: KeyedSubtree(key: ValueKey(id), child: child),
      );
}

/// 电脑版进出页面：旧的先很快淡掉，新的再淡入并往上浮一小段，不会叠在一起；返回时反过来。
class DesktopPageTransitions extends PageTransitionsBuilder {
  const DesktopPageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(
        opacity: secondaryAnimation.drive(
          Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: const Interval(0, 0.3))),
        ),
        child: RiseIn(animation: animation, child: child),
      );
}

class RiseIn extends StatelessWidget {
  const RiseIn({super.key, required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: const Interval(0.22, 0.85, curve: Curves.easeOut))),
        child: AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, 26 * (1 - Motion.curve.transform(animation.value))),
            child: child,
          ),
        ),
      );
}

/// 电脑版三个标签的页面：往右边的标签走就从右边滑进来，往左反过来，旧的同时淡出。
/// 平时和手机上一样，看不见的页面留着但不画。
class DesktopTabs extends StatefulWidget {
  const DesktopTabs({super.key, required this.shell, required this.children});
  final StatefulNavigationShell shell;
  final List<Widget> children;

  @override
  State<DesktopTabs> createState() => _DesktopTabsState();
}

class _DesktopTabsState extends State<DesktopTabs> with SingleTickerProviderStateMixin {
  late int _index = widget.shell.currentIndex;
  int _from = 0;
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() {});
    });

  @override
  void didUpdateWidget(DesktopTabs old) {
    super.didUpdateWidget(old);
    final to = widget.shell.currentIndex;
    if (to == _index) return;
    _from = _index;
    _index = to;
    MediaQuery.disableAnimationsOf(context) ? _move.value = 1 : _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side = _index > _from ? 1.0 : -1.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final (i, child) in widget.children.indexed)
          Offstage(
            offstage: i != _index && !(i == _from && !_move.isCompleted),
            child: TickerMode(
              enabled: i == _index,
              child: IgnorePointer(
                ignoring: i != _index,
                child: AnimatedBuilder(
                  animation: _move,
                  child: child,
                  builder: (_, child) {
                    final v = Motion.curve.transform(_move.value);
                    final here = i == _index;
                    return Opacity(
                      // 旧的先淡掉，新的再显出来，不叠在一起。
                      opacity: here
                          ? const Interval(0.12, 0.6).transform(_move.value)
                          : 1 - const Interval(0, 0.2).transform(_move.value),
                      child: Transform.translate(
                        offset: Offset(here ? 48 * side * (1 - v) : -32 * side * v, 0),
                        child: child,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}
