import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform.dart';
import '../router.dart';
import '../screens/desktop/desktop_player.dart';
import '../state/dock.dart';
import '../state/library.dart';
import '../state/feeds.dart';
import '../state/player.dart';
import '../state/search_box.dart';
import '../state/settings.dart';
import '../state/window.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'app_mark.dart';
import 'common.dart';
import 'cover.dart';
import 'desktop_popup.dart';
import 'mini_player.dart';
import 'now_playing_panel.dart';
import 'scroll_hide_dock.dart';
import 'window_bar.dart';

/// 电脑上按住鼠标也能左右拖动分类、横滑列表（默认只有触屏能拖）。
class DesktopScrollBehavior extends MaterialScrollBehavior {
  const DesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, if (isDesktop) PointerDeviceKind.mouse};
}

/// 电脑版的外框，手机上什么都不做。页面本身还是路由里的那些，外框只负责导航和正在播放：
/// - 三栏：左边导航和订阅，右边一直是正在播放；
/// - 顶栏：导航在上，底部一条长波浪播放条；
/// - 一屏：左边正在播放，右边首页是 [DesktopBoard]，其他页面也开在右边。
///
/// 系统标题栏去掉了，每种布局的顶上一行兼做标题栏（[WindowBar]、[WindowButtons]）。
/// 迷你小窗时只显示 [MiniPlayer]，页面在后面按原来的大小留着。
///
/// 键盘：空格播放 / 暂停，左右方向键后退 15 秒 / 前进 30 秒，Esc 返回，Ctrl+K 搜索，Ctrl+M 迷你小窗；
/// 鼠标侧键也能返回。
class DesktopFrame extends ConsumerStatefulWidget {
  const DesktopFrame({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<DesktopFrame> createState() => _DesktopFrameState();
}

class _DesktopFrameState extends ConsumerState<DesktopFrame> with TickerProviderStateMixin {
  /// 换布局时整个页面导航搬到新位置，不重建，停在原来的页面。
  final _pages = GlobalKey();
  late final _delegate = ref.read(routerProvider).routerDelegate;
  String _path = '/';
  Size _fullSize = const Size(1280, 820);

  /// 导航里亮着哪一项：打开大播放页时不变，免得展开的同时黄色块还在跑。
  String _navPath = '/';

  /// 大播放页从正在播放的那块长到整个窗口（0→1），收起时缩回去。
  late final _big = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 420),
  )..addStatusListener(_onBig);
  late final _bigCurve =
      CurvedAnimation(parent: _big, curve: Curves.easeInOutCubicEmphasized, reverseCurve: Curves.easeInOutCubic);
  ({Rect? panel, Rect? cover}) _from = (panel: null, cover: null);

  /// 整个画面一下子换样子时（换布局、换外观、进出回顾），把换之前的画面盖在上面淡掉。
  final _screen = GlobalKey();
  ui.Image? _old;
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 340))
    ..addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      setState(() {
        _old?.dispose();
        _old = null;
      });
    });

  @override
  void initState() {
    super.initState();
    if (!isDesktop) return;
    _big;
    _bigCurve;
    _fade;
    _delegate.addListener(_onRoute);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    if (isDesktop) {
      _delegate.removeListener(_onRoute);
      HardwareKeyboard.instance.removeHandler(_onKey);
      _bigCurve.dispose();
      _big.dispose();
      _fade.dispose();
      _old?.dispose();
    }
    super.dispose();
  }

  static double _headerHeight(DesktopLayout layout) => switch (layout) {
        DesktopLayout.columns => 52,
        DesktopLayout.topBar => 80,
        DesktopLayout.board => 60,
      };

  void _onRoute() {
    final config = _delegate.currentConfiguration;
    final path = config.isEmpty ? '/' : config.last.matchedLocation;
    if (path == _path) return;
    // 路由可能在构建过程中通知，等这一帧画完再更新外框。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || path == _path) return;
      final entering = path == '/search' && !_path.startsWith('/search');
      final was = _path;
      if (_plain(path) != _plain(was)) _crossfade();
      if (path == '/player') _from = playerPanelRects();
      if (was == '/player') ref.read(bigPlayerSettledProvider.notifier).state = false;
      setState(() {
        _path = path;
        if (path != '/player') _navPath = path;
      });
      if (entering) _focusSearch(clear: true);
      if (path == '/player') _still ? _big.value = 1 : _big.forward();
      if (was == '/player') _collapse();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  static bool _plain(String path) => path == '/onboarding' || path == '/recap';

  void _onBig(AnimationStatus s) {
    if (s == AnimationStatus.completed && _path == '/player') {
      ref.read(bigPlayerSettledProvider.notifier).state = true;
    }
    if (s.isCompleted || s.isDismissed) setState(() {});
  }

  /// 外框这一帧刚摆回来，还被大播放页盖着；等它排好，知道往哪里缩再开始。
  void _collapse() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _path == '/player') return;
      setState(() => _from = playerPanelRects());
      _still ? _big.value = 0 : _big.reverse();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _crossfade() {
    final screen = _screen.currentContext?.findRenderObject();
    if (screen is! RenderRepaintBoundary || _still || ref.read(windowProvider).mini) return;
    try {
      final image = screen.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
      _old?.dispose();
      _old = image;
    } on Object {
      return; // 画面正好还没画完，就直接换。
    }
    _fade.forward(from: 0);
  }

  void _back() {
    final router = ref.read(routerProvider);
    if (router.canPop()) {
      router.pop();
    } else if (_path != '/' && _path != '/onboarding') {
      router.go('/');
    }
  }

  void _search() {
    if (_path.startsWith('/search')) {
      _focusSearch();
    } else {
      ref.read(routerProvider).push('/search');
    }
  }

  /// 新页面会抢走焦点，等它抢完（下一帧）再给胶囊里的搜索框。
  void _focusSearch({bool clear = false}) {
    final box = ref.read(searchBoxProvider);
    if (clear) box.controller.clear();
    ref.read(dockVisibleProvider.notifier).state = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && box.focus.context != null) box.focus.requestFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// 在胶囊里回车：先从搜索结果打开的页面退回搜索页。
  void _submitSearch(String text) {
    if (text.trim().isEmpty) return;
    final router = ref.read(routerProvider);
    while (router.routerDelegate.currentConfiguration.last.matchedLocation != '/search' && router.canPop()) {
      router.pop();
    }
    ref.read(searchBoxProvider).submit?.call(text);
  }

  void _closeSearch() {
    final router = ref.read(routerProvider);
    while (router.routerDelegate.currentConfiguration.last.matchedLocation.startsWith('/search') && router.canPop()) {
      router.pop();
    }
  }

  bool _onKey(KeyEvent e) {
    final mini = ref.read(windowProvider).mini;
    if (e is! KeyDownEvent || _path == '/onboarding' || (!mini && desktopPopupOpen)) return false; // 弹出菜单、面板时按键归它们
    final key = e.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed && key == LogicalKeyboardKey.keyM) {
      if (mini || ref.read(playerProvider).episode != null) ref.read(windowProvider.notifier).setMini(!mini);
      return true;
    }
    if (mini && key == LogicalKeyboardKey.escape) {
      ref.read(windowProvider.notifier).setMini(false);
      return true;
    }
    if (!mini && keyboard.isControlPressed && key == LogicalKeyboardKey.keyK) {
      _search();
      return true;
    }
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) return false;
    if (key == LogicalKeyboardKey.escape) {
      _back();
      return true;
    }
    // 正在输入文字时不抢按键。
    if (!mini && FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    if (ref.read(playerProvider).episode == null) return false;
    final player = ref.read(playerProvider.notifier);
    if (key == LogicalKeyboardKey.space) {
      player.toggle();
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      player.skip(-15);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      player.skip(30);
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) return widget.child;
    final layout = ref.watch(settingsProvider.select((s) => s.desktopLayout));
    ref.listen(
      settingsProvider.select((s) => (s.desktopLayout, s.isBlock, s.isSimple, s.themeMode, s.locale)),
      (_, __) => _crossfade(),
    );
    final settled = ref.watch(bigPlayerSettledProvider);
    // 页面一直铺到窗口顶上和播放条后面，标题栏、播放条浮在上面，所以要告诉页面让出多少。
    final whole = _plain(_path) || (_path == '/player' && ref.watch(bigPlayerSettledProvider));
    final hasBar = layout == DesktopLayout.topBar && ref.watch(playerProvider.select((p) => p.episode != null));
    final insets = whole ? EdgeInsets.zero : EdgeInsets.only(top: _headerHeight(layout), bottom: hasBar ? 104 : 0);
    // 页面只看得到自己那一块的大小。
    final pages = KeyedSubtree(
      key: _pages,
      child: LayoutBuilder(
        builder: (context, box) => MediaQuery(
          data: MediaQuery.of(context).copyWith(size: box.biggest, padding: insets, viewPadding: insets),
          child: SearchInFrame(
            value: switch (layout) {
              DesktopLayout.columns => MediaQuery.sizeOf(this.context).width >= 1080,
              DesktopLayout.topBar => true,
              DesktopLayout.board => false,
            },
            child: ClipRect(child: widget.child),
          ),
        ),
      ),
    );
    if (ref.watch(windowProvider.select((w) => w.mini))) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(
            child: TickerMode(
              enabled: false,
              child: OverflowBox(
                minWidth: _fullSize.width,
                maxWidth: _fullSize.width,
                minHeight: _fullSize.height,
                maxHeight: _fullSize.height,
                child: ExcludeFocus(child: pages),
              ),
            ),
          ),
          const Material(child: MiniPlayer()),
        ],
      );
    }
    _fullSize = MediaQuery.sizeOf(context);
    final player = _path == '/player';
    final bare = _plain(_path) || (player && settled);
    final moving = !bare && (player || !_big.isDismissed);
    return Listener(
      onPointerDown: (e) {
        if (e.buttons & kBackMouseButton != 0) _back();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            key: _screen,
            child: Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  bare
                      ? _bare(pages, layout)
                      : switch (layout) {
                          DesktopLayout.columns => _columns(context, pages),
                          DesktopLayout.topBar => _topBar(context, pages),
                          DesktopLayout.board => _board(context, pages),
                        },
                  if (moving) _growing(layout),
                ],
              ),
            ),
          ),
          if (_old case final old?)
            IgnorePointer(
              child: RawImage(
                image: old,
                fit: BoxFit.fill,
                opacity: ReverseAnimation(_fade).drive(CurveTween(curve: Curves.easeInOut)),
              ),
            ),
        ],
      ),
    );
  }

  /// 正在展开或收起的大播放页，盖在外框上面；窗口按钮一直在最上层。
  Widget _growing(DesktopLayout layout) {
    final size = MediaQuery.sizeOf(context);
    final from = _from.panel ?? Rect.fromLTWH(size.width / 4, size.height, size.width / 2, 0);
    return Stack(
      fit: StackFit.expand,
      children: [
        AbsorbPointer(
          child: AnimatedBuilder(
            animation: _bigCurve,
            builder: (_, child) {
              final t = _bigCurve.value;
              return Opacity(
                opacity: (_big.value * 8).clamp(0.0, 1.0),
                child: ClipRRect(
                  clipper: _RectClip(RRect.fromRectAndRadius(
                    Rect.lerp(from, Offset.zero & size, t)!,
                    Radius.circular(Radii.dock * (1 - t)),
                  )),
                  child: child,
                ),
              );
            },
            child: DesktopPlayerPage(key: bigPlayerKey, enter: _bigCurve, from: _from.cover),
          ),
        ),
        Positioned(left: 72, right: 0, top: 0, child: _buttonBar(layout)),
      ],
    );
  }

  /// 右上角的窗口按钮，高度和各布局的标题栏一致，展开大播放页时位置不动。
  Widget _buttonBar(DesktopLayout layout) => WindowBar(
        height: _headerHeight(layout),
        child: const Align(
          alignment: Alignment.centerRight,
          child: Padding(padding: EdgeInsets.only(right: 12), child: WindowButtons()),
        ),
      );

  /// 大播放页的颜色铺到顶，按钮浮在上面；引导和回顾右上角有自己的按钮，让出一行。
  Widget _bare(Widget pages, DesktopLayout layout) {
    if (_path != '/player') return Column(children: [_buttonBar(layout), Expanded(child: pages)]);
    return Stack(
      children: [
        Positioned.fill(child: pages),
        // 左上角留给收起按钮。
        Positioned(left: 72, right: 0, top: 0, child: _buttonBar(layout)),
      ],
    );
  }

  Widget _columns(BuildContext context, Widget pages) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 1080;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
            width: narrow ? 84 : 232,
            child: _SideNav(path: _navPath, narrow: narrow, nav: _nav(vertical: true, iconOnly: narrow))),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: pages),
                    SizedBox(
                      width: narrow ? 292 : 336,
                      child: const Padding(padding: EdgeInsets.fromLTRB(4, 52, 12, 12), child: NowPlayingColumn()),
                    ),
                  ],
                ),
              ),
              const _FloatingHeader(height: 52),
            ],
          ),
        ),
      ],
    );
  }

  Widget _nav({required bool vertical, bool iconOnly = false}) => _NavCapsule(
        path: _navPath,
        vertical: vertical,
        iconOnly: iconOnly,
        onSearch: _search,
        onSubmit: _submitSearch,
        onClose: _closeSearch,
      );

  Widget _topBar(BuildContext context, Widget pages) {
    return Stack(
      children: [
        Positioned.fill(child: pages),
        const Positioned(left: 0, right: 0, bottom: 0, child: NowPlayingBar()),
        _FloatingHeader(
          height: 80,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
            child: Row(
              children: [
                const Expanded(child: Align(alignment: Alignment.centerLeft, child: _Brand())),
                _nav(vertical: false),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _board(BuildContext context, Widget pages) {
    final left = MediaQuery.sizeOf(context).width < 1080 ? 292.0 : 350.0;
    return Stack(
      children: [
        Positioned(left: left, right: 0, top: 0, bottom: 0, child: pages),
        Positioned(
          left: 0,
          width: left,
          top: 60,
          bottom: 0,
          child: const Padding(padding: EdgeInsets.fromLTRB(10, 0, 10, 10), child: NowPlayingColumn()),
        ),
        _FloatingHeader(
          height: 60,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 0, 0),
            child: Row(
              children: [
                const _Brand(),
                const Spacer(),
                SizedBox(width: 230, child: _SearchPill(onTap: _search)),
                const SizedBox(width: 6),
                TapIcon(
                  icon: Icons.person_outline_rounded,
                  label: ref.watch(stringsProvider).me,
                  onTap: () => ref.read(routerProvider).go('/me'),
                ),
                const SizedBox(width: _FloatingHeader.buttons),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 浮在页面上面的标题栏。往下滑时 [child]（名字、导航）收起来，内容一直到窗口顶；往回滑、换页，
/// 或者鼠标移到窗口最上边，就回来。窗口按钮跟着一起收。
/// 三栏没有 [child]：按钮下面是固定的右栏，不挡内容，所以一直在。
class _FloatingHeader extends ConsumerWidget {
  const _FloatingHeader({required this.height, this.child});
  final double height;
  final Widget? child;

  static const buttons = 164.0;
  static const _strip = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(dockVisibleProvider);
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: height,
      child: Stack(
        children: [
          // 回滑到一半时，导航下面垫一层往下渐隐的底色，字不会叠在内容上，也没有一条硬边。
          if (child != null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: height,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: shown ? 1 : 0,
                  duration: Motion.dock,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [bg, bg, bg.withValues(alpha: 0)],
                        stops: const [0, 0.72, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(left: 0, right: 0, top: 0, height: shown ? height : _strip, child: const WindowDragArea()),
          if (child == null) Positioned(right: 0, width: 292, top: 0, height: height, child: const WindowDragArea()),
          if (!shown)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: _strip,
              child: MouseRegion(
                opaque: false,
                hitTestBehavior: HitTestBehavior.translucent,
                onEnter: (_) => ref.read(dockVisibleProvider.notifier).state = true,
              ),
            ),
          if (child case final child?)
            Positioned(left: 0, right: 0, top: 0, height: height, child: HideOnScroll(child: child)),
          Positioned(
            right: 12,
            top: 0,
            height: height,
            child: child == null
                ? const Center(child: WindowButtons())
                : const HideOnScroll(child: Center(child: WindowButtons())),
          ),
        ],
      ),
    );
  }
}

/// 图标和名字，点了回首页。
class _Brand extends ConsumerWidget {
  const _Brand({this.markOnly = false});
  final bool markOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    return Semantics(
      button: true,
      label: s.home,
      child: Clickable(
        onTap: () => ref.read(routerProvider).go('/'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppMark(size: 36),
            if (!markOnly) ...[
              const SizedBox(width: 10),
              Text(s.appName, style: blockText(22, color: context.colors.textPrimary)),
            ],
          ],
        ),
      ),
    );
  }
}

class _SearchPill extends ConsumerWidget {
  const _SearchPill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final c = context.colors;
    final style = context.text.labelLarge?.copyWith(color: c.textTertiary, fontWeight: FontWeight.w600);
    return Semantics(
      button: true,
      label: s.search,
      excludeSemantics: true,
      child: Clickable(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: c.segmentTrack, borderRadius: BorderRadius.circular(22)),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 20, color: c.textPrimary),
              const SizedBox(width: 8),
              Expanded(child: Text(s.search, style: style)),
              Text('Ctrl K', style: style?.copyWith(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 首页 / 资料库 / 我的 / 搜索：黑色胶囊，选中的一项是黄色。横竖两种排法。
/// 点搜索，黄色块就地展开成输入框；横排时前三项同时收成图标让出位置。
class _NavCapsule extends ConsumerStatefulWidget {
  const _NavCapsule({
    required this.path,
    required this.vertical,
    required this.onSearch,
    required this.onSubmit,
    required this.onClose,
    this.iconOnly = false,
  });
  final String path;
  final bool vertical;
  final bool iconOnly;
  final VoidCallback onSearch;
  final ValueChanged<String> onSubmit;
  final VoidCallback onClose;

  /// 亮着第几项，搜索是第 3 项。
  int get index => path.startsWith('/search')
      ? 3
      : path.startsWith('/library')
          ? 1
          : path.startsWith('/me')
              ? 2
              : 0;

  @override
  ConsumerState<_NavCapsule> createState() => _NavCapsuleState();
}

class _NavCapsuleState extends ConsumerState<_NavCapsule> with TickerProviderStateMixin {
  static const _icon = 44.0, _closed = 412.0, _open = 500.0, _step = _icon + 2;

  /// 搜索展开了多少。
  late final _expand = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.index == 3 ? 1 : 0,
  );
  late final _expandCurve = CurvedAnimation(
    parent: _expand,
    curve: Curves.easeInOutCubicEmphasized,
    reverseCurve: Curves.easeInOutCubicEmphasized.flipped,
  );

  /// 黄色块滑动：朝前的一边先走，后面一边慢半拍跟上，中途会拉长。单位是第几项。
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 440), value: 1);
  late (double, double) _was = (widget.index.toDouble(), widget.index.toDouble());
  late double _to = widget.index.toDouble();
  static const _lead = Cubic(0.2, 0.85, 0.25, 1), _trail = Cubic(0.5, 0.05, 0.2, 1);

  (double, double) get _edges {
    final (a, b) = _was;
    final down = _to > (a + b) / 2;
    return (
      lerpDouble(a, _to, (down ? _trail : _lead).transform(_slide.value))!,
      lerpDouble(b, _to, (down ? _lead : _trail).transform(_slide.value))!,
    );
  }

  @override
  void didUpdateWidget(_NavCapsule old) {
    super.didUpdateWidget(old);
    final to = widget.index;
    if (to == old.index) return;
    final still = MediaQuery.disableAnimationsOf(context);
    _was = _edges;
    _to = to.toDouble();
    still ? _slide.value = 1 : _slide.forward(from: 0);
    if (still) {
      _expand.value = to == 3 ? 1 : 0;
    } else {
      to == 3 ? _expand.forward() : _expand.reverse();
    }
  }

  @override
  void dispose() {
    _expandCurve.dispose();
    _expand.dispose();
    _slide.dispose();
    super.dispose();
  }

  bool get vertical => widget.vertical;
  bool get iconOnly => widget.iconOnly;
  VoidCallback get onSearch => widget.onSearch;
  ValueChanged<String> get onSubmit => widget.onSubmit;
  VoidCallback get onClose => widget.onClose;

  @override
  Widget build(BuildContext context) {
    ref.watch(stringsProvider);
    return AnimatedBuilder(
      animation: Listenable.merge([_expandCurve, _slide]),
      builder: (context, _) => _build(context, widget.index == 3, _expandCurve.value),
    );
  }

  Widget _build(BuildContext context, bool searching, double t) {
    final s = ref.read(stringsProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = [
      ('/', Icons.home_rounded, s.home),
      ('/library', Icons.grid_view_rounded, s.library),
      ('/me', Icons.person_rounded, s.me),
    ];
    // 横排时收起多少：1 只剩图标。
    final fold = iconOnly ? 1.0 : (vertical ? 0.0 : t);
    final width = lerpDouble(_closed, _open, t)!;
    final itemWidth = lerpDouble((_closed - 10 - _icon) / 3, _icon, t)!;
    final (first, last) = _edges;
    // 黄色块盖住一项多少，这一项的字就变黑多少。
    double covered(int i) => (math.min(last, i.toDouble()) - math.max(first, i.toDouble()) + 1).clamp(0.0, 1.0);
    final buttons = [
      for (final (i, (to, icon, label)) in items.indexed)
        SizedBox(
          width: vertical ? null : itemWidth,
          height: _icon,
          child: Semantics(
            button: true,
            selected: i == widget.index,
            label: label,
            excludeSemantics: true,
            child: Clickable(
              onTap: () => ref.read(routerProvider).go(to),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 14 * (1 - fold)),
                child: Builder(builder: (context) {
                  final ink = Color.lerp(Colors.white, kInk, covered(i))!;
                  return Row(
                    mainAxisAlignment: vertical && !iconOnly ? MainAxisAlignment.start : MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 21, color: ink),
                      if (fold < 1) ...[
                        SizedBox(width: 9 * (1 - fold)),
                        Flexible(
                          child: Opacity(
                            opacity: (1 - fold * 2).clamp(0.0, 1.0),
                            child: Text(label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: fold == 0 ? TextOverflow.ellipsis : TextOverflow.clip,
                                style: context.text.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
    ];
    final search = _search(context, ref, s, searching, t, covered(3));
    final block = DecoratedBox(
      decoration:
          BoxDecoration(color: BlockTone.sun.of(context), borderRadius: BorderRadius.circular(vertical ? 19 : 22)),
    );
    // 横排时每一项的右边界；最后一项一直到头。
    final inner = width - 10;
    double right(double i) => i <= 2 ? (i + 1) * itemWidth : lerpDouble(3 * itemWidth, inner, i - 2)!;
    // 滑动途中，黄色块盖到哪里，字就从哪里变黑，边缘对得上。停下来后不再遮，输入框的选中底色才正常。
    final moving = _slide.isAnimating;
    Widget inked(Widget child) => ShaderMask(
          blendMode: moving ? BlendMode.srcIn : BlendMode.dst,
          shaderCallback: (rect) {
            final start = vertical ? first * _step : first * itemWidth;
            final end = vertical ? last * _step + _icon : right(last);
            final length = vertical ? rect.height : rect.width;
            final a = (start / length).clamp(0.0, 1.0), b = (end / length).clamp(0.0, 1.0);
            return LinearGradient(
              begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
              end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
              colors: const [Colors.white, Colors.white, kInk, kInk, Colors.white, Colors.white],
              stops: [0, a, a, b, b, 1],
            ).createShader(rect);
          },
          child: child,
        );
    return Container(
      width: vertical ? null : width,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF38323F) : kInk,
        borderRadius: BorderRadius.circular(vertical ? 24 : 27),
      ),
      child: vertical
          ? Stack(
              children: [
                Positioned(left: 0, right: 0, top: first * _step, height: (last - first) * _step + _icon, child: block),
                inked(Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, b) in [...buttons, search].indexed) ...[if (i > 0) const SizedBox(height: 2), b],
                  ],
                )),
              ],
            )
          : SizedBox(
              height: _icon,
              child: Stack(
                children: [
                  Positioned(
                      left: first * itemWidth, width: right(last) - first * itemWidth, top: 0, bottom: 0, child: block),
                  inked(Row(children: [...buttons, Expanded(child: search)])),
                ],
              ),
            ),
    );
  }

  Widget _search(BuildContext context, WidgetRef ref, AppLocalizations s, bool searching, double t, double covered) {
    final box = ref.read(searchBoxProvider);
    final color = Color.lerp(Colors.white, kInk, covered)!;
    final style = context.text.labelLarge?.copyWith(color: kInk, fontWeight: FontWeight.w700, fontSize: 15);
    final open = searching && !iconOnly;
    final icon = Icon(Icons.search_rounded, size: 21, color: color);
    return Semantics(
      button: !open,
      label: open ? null : s.search,
      excludeSemantics: !open,
      child: Clickable(
        onTap: onSearch,
        child: SizedBox(
          height: _icon,
          child: iconOnly || (!vertical && t == 0 && !open)
              ? Center(child: icon)
              : Row(
                  children: [
                    // 竖排时和上面几项的图标、文字对齐。
                    SizedBox(
                      width: _icon,
                      child: vertical
                          ? Padding(
                              padding: const EdgeInsets.only(left: 14),
                              child: Align(alignment: Alignment.centerLeft, child: icon),
                            )
                          : Center(child: icon),
                    ),
                    Expanded(
                      child: open
                          ? Opacity(
                              opacity: t * covered,
                              // Esc 由外框处理；输入框自己也会发一个，这里接住，免得找不到处理者报错。
                              child: Actions(
                                  actions: {DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => null)},
                                  child: TextField(
                                    controller: box.controller,
                                    focusNode: box.focus,
                                    textInputAction: TextInputAction.search,
                                    onSubmitted: onSubmit,
                                    style: style,
                                    cursorColor: kInk,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      isCollapsed: true,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      hintText: vertical ? s.search : s.searchHint,
                                      hintMaxLines: 1,
                                      hintStyle: style?.copyWith(color: kInk.withValues(alpha: 0.72)),
                                    ),
                                  )),
                            )
                          : vertical
                              ? Opacity(
                                  opacity: 1 - t,
                                  child: Text(s.search,
                                      maxLines: 1,
                                      style: context.text.labelLarge
                                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                                )
                              : const SizedBox.shrink(),
                    ),
                    if (open)
                      SizedBox(
                        width: 38 * t,
                        child: Semantics(
                          button: true,
                          label: s.windowClose,
                          excludeSemantics: true,
                          child: Clickable(
                            onTap: onClose,
                            child: SizedBox(
                              height: _icon,
                              child: Icon(Icons.close_rounded, size: 19 * t, color: kInk),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 三栏的左栏：导航、搜索、订阅的节目和未听集数。窗口窄时只剩图标。
class _SideNav extends ConsumerWidget {
  const _SideNav({required this.path, required this.narrow, required this.nav});
  final String path;
  final bool narrow;
  final Widget nav;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final all = ref.watch(episodesProvider);
    final subs = ref.watch(subscriptionsProvider);
    final shows = sortShows(
      ref.watch(showsProvider).where((x) => subs.contains(x.id)).toList(),
      all,
      ref.watch(librarySortProvider),
    );
    final unplayed = <String, int>{};
    for (final e in all) {
      if (e.listened == Duration.zero) unplayed[e.showId] = (unplayed[e.showId] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
      child: Column(
        crossAxisAlignment: narrow ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
        children: [
          WindowBar(
            height: 60,
            child: Padding(
              padding: EdgeInsets.only(left: narrow ? 0 : 4),
              child: Align(
                alignment: narrow ? Alignment.center : Alignment.centerLeft,
                child: _Brand(markOnly: narrow),
              ),
            ),
          ),
          const SizedBox(height: 4),
          nav,
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: shows.length,
              itemBuilder: (_, i) {
                final show = shows[i];
                final n = unplayed[show.id] ?? 0;
                final here = path.endsWith('/show/${show.id}');
                return Semantics(
                  button: true,
                  label: show.title,
                  excludeSemantics: true,
                  child: _SideShow(
                    selected: here,
                    onTap: () => ref.read(routerProvider).go('/show/${show.id}'),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: narrow ? 0 : 8),
                      child: Row(
                        mainAxisAlignment: narrow ? MainAxisAlignment.center : MainAxisAlignment.start,
                        children: [
                          Cover(show: show, size: 34, radius: 11),
                          if (!narrow) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(show.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
                            ),
                            if (n > 0)
                              Text(n > 99 ? '99+' : '$n',
                                  style: context.text.bodySmall
                                      ?.copyWith(color: c.accentText, fontWeight: FontWeight.w800)),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 左栏里的一档节目：指上去垫一层淡底色，当前打开的底色深一些。
class _SideShow extends StatefulWidget {
  const _SideShow({required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_SideShow> createState() => _SideShowState();
}

class _SideShowState extends State<_SideShow> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _over = true),
        onExit: (_) => setState(() => _over = false),
        child: Clickable(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.state,
            height: 48,
            decoration: BoxDecoration(
              color: context.colors.segmentTrack.withValues(alpha: widget.selected ? 1 : (_over ? 0.5 : 0)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: widget.child,
          ),
        ),
      );
}

class _RectClip extends CustomClipper<RRect> {
  const _RectClip(this.rect);
  final RRect rect;

  @override
  RRect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClip old) => old.rect != rect;
}

/// 页面在宽窗口里不无限拉宽，居中留白。手机上原样返回。
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.max = 860});
  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) return child;
    final media = MediaQuery.of(context);
    if (media.size.width <= max) return child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: max,
          child: MediaQuery(data: media.copyWith(size: Size(max, media.size.height)), child: child),
        ),
      ),
    );
  }
}
