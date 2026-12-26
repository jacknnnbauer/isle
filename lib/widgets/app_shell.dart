import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../platform.dart';
import '../state/dock.dart';
import '../state/settings.dart';
import '../theme/tokens.dart';
import 'block_dock.dart';
import 'glass_dock.dart';
import 'scroll_hide_dock.dart';

/// 三个 Tab 的外壳：页面全屏铺满，悬浮底栏叠在上方，随滚动下沉隐藏。
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  GoRouterDelegate? _delegate;

  /// 首页根页上次侧滑返回的时间：2 秒内再滑一次才退出，防止误触直接回桌面。
  DateTime? _lastBackAt;
  static const _exitWindow = Duration(seconds: 2);

  void _onRootBack() {
    final now = DateTime.now();
    final last = _lastBackAt;
    if (last != null && now.difference(last) < _exitWindow) {
      SystemNavigator.pop();
      return;
    }
    _lastBackAt = now;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ref.read(stringsProvider).backAgainToExit),
        behavior: SnackBarBehavior.floating,
        duration: _exitWindow,
      ));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delegate = GoRouter.of(context).routerDelegate;
    if (delegate != _delegate) {
      _delegate?.removeListener(_onRouteChanged);
      _delegate = delegate..addListener(_onRouteChanged);
    }
  }

  @override
  void dispose() {
    _delegate?.removeListener(_onRouteChanged);
    super.dispose();
  }

  /// 任何导航（进入、返回、切 Tab）后底栏都归位：上一页滑到一半把它藏起来了，换页后不能还藏着。
  void _onRouteChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(dockVisibleProvider.notifier).state = true;
    });
  }

  void _goTab(int i) {
    ref.read(dockVisibleProvider.notifier).state = true;
    widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    // 电脑版的导航在外框里（DesktopFrame），这里只放页面。
    if (isDesktop) return Scaffold(body: shell);
    final visible = ref.watch(dockVisibleProvider);
    final inset = MediaQuery.paddingOf(context).bottom;
    // 系统返回（含 Android 侧滑）：Android 13+ 要求 App 事先声明「返回由我处理」，声明来自最外层导航。
    // 节目页等是开在 Tab 内层导航里的，外层只有这一页、报告「不能返回」，系统就直接退回桌面（2026-10-05）。
    // 这里拦住外层：路由会先退内层页面；内层没有可退的才到这里——非首页 Tab 先回首页，首页再退出 App。
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (shell.currentIndex != 0) {
          shell.goBranch(0);
        } else {
          _onRootBack();
        }
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            // 每个 Tab 的内层导航在根页时会报告「不能返回」，冒泡上去会盖掉外层 PopScope 的声明。
            // 外层总能处理（回首页 Tab / 退出），所以把它们改报成「能处理」。
            Positioned.fill(
              child: NotificationListener<NavigationNotification>(
                onNotification: (n) {
                  if (n.canHandlePop) return false;
                  const NavigationNotification(canHandlePop: true).dispatch(context);
                  return true;
                },
                child: shell,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: inset > 0 ? 30 : 16,
              child: AnimatedSlide(
                offset: visible ? Offset.zero : const Offset(0, 2.2),
                duration: Motion.dock,
                curve: Motion.curve,
                child: context.colors.block
                    ? BlockDock(index: shell.currentIndex, onTap: _goTab)
                    : GlassDock(index: shell.currentIndex, onTap: _goTab),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 不在 Tab 外壳里的页面（搜索等）只在右下角放播放圈。
/// 播放圈和底栏一样随滚动下沉隐藏、回滑浮现（同一个 dockVisibleProvider）。
class OrbOverlay extends ConsumerWidget {
  const OrbOverlay({super.key, required this.child, required this.orb});
  final Widget child;
  final Widget orb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final visible = ref.watch(dockVisibleProvider);
    return Stack(
      children: [
        Positioned.fill(child: ScrollHideDock(child: child)),
        Positioned(
          right: 16,
          bottom: inset > 0 ? 30 : 16,
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedSlide(
              offset: visible ? Offset.zero : const Offset(0, 2.2),
              duration: Motion.dock,
              curve: Motion.curve,
              child: orb,
            ),
          ),
        ),
      ],
    );
  }
}
