import 'package:flutter/material.dart';

import '../platform.dart';

/// 电脑版里菜单、面板、对话框用的导航：在整个外框之上，遮罩能盖住标题栏和播放条。
/// 页面自己的导航在外框里面，从那里弹会被这两条压住。
final _popups = GlobalKey<NavigatorState>();

/// 弹出面板时用的 context：手机上就是页面自己的。
BuildContext popupContext(BuildContext context) => isDesktop ? _popups.currentContext ?? context : context;

/// 有没有菜单、面板正开着。
bool get desktopPopupOpen => _popups.currentState?.canPop() ?? false;

/// 最近一次按下鼠标的位置：菜单从这里弹出来。
Offset? _pointer;

class DesktopPopupHost extends StatelessWidget {
  const DesktopPopupHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _pointer = e.position,
        child: HeroControllerScope.none(
          child: Navigator(
            key: _popups,
            pages: [_FramePage(child)],
            onDidRemovePage: (_) {},
          ),
        ),
      );
}

class _FramePage extends Page<void> {
  const _FramePage(this.child) : super(key: const ValueKey('frame'));
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
        settings: this,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        // 从路由上取当前的页面：外面重建时换成新的。
        pageBuilder: (context, _, __) => (ModalRoute.of(context)!.settings as _FramePage).child,
      );
}

/// 从鼠标点的地方弹出一个小菜单：靠下就往上开，靠右就往左开，始终在窗口里。
Future<void> showPointerMenu({required WidgetBuilder builder, required Color color, required double radius}) {
  final context = _popups.currentContext!;
  final size = MediaQuery.sizeOf(context);
  final at = _pointer ?? size.center(Offset.zero);
  final up = at.dy > size.height / 2, left = at.dx > size.width / 2;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, __) => CustomSingleChildLayout(
      delegate: _MenuPosition(at, up: up, left: left),
      child: Material(
        color: color,
        elevation: 14,
        shadowColor: Colors.black45,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(radius),
        child: SingleChildScrollView(child: Builder(builder: builder)),
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: curve,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curve),
          // 从点的那一处长开。
          alignment: Alignment(at.dx / size.width * 2 - 1, at.dy / size.height * 2 - 1),
          child: child,
        ),
      );
    },
  );
}

class _MenuPosition extends SingleChildLayoutDelegate {
  const _MenuPosition(this.at, {required this.up, required this.left});
  final Offset at;
  final bool up;
  final bool left;

  static const _margin = 12.0;
  static const _gap = 18.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) => BoxConstraints(
        minWidth: 280,
        maxWidth: 280,
        maxHeight: (up ? at.dy : box.maxHeight - at.dy) - _gap - _margin,
      );

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
        (left ? at.dx - child.width + _gap : at.dx - _gap).clamp(_margin, size.width - child.width - _margin),
        up ? at.dy - child.height - _gap : at.dy + _gap,
      );

  @override
  bool shouldRelayout(_MenuPosition old) => at != old.at || up != old.up || left != old.left;
}
