import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../platform.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'scroll_hide_dock.dart';

/// 顶部按钮的配色：在色块上时没有底、用色块的字色；滑过色块后加一个圆底，压在内容上也看得清。
typedef HeroActions = List<Widget> Function(Color color, Color? background);

/// 色块外观的详情页（节目、单集）：顶部整块是节目的颜色，下面是内容。
/// 顶部按钮跟底栏一起随滚动收起、回滑出现。
class BlockHeroPage extends StatefulWidget {
  const BlockHeroPage({
    super.key,
    required this.tone,
    required this.hero,
    required this.children,
    required this.actions,
    this.decoration,
  });

  final BlockTone tone;
  final Widget hero;

  /// 逐行传进来、按需构建；大节目有上千集，不要包成一个 Column。
  final List<Widget> children;
  final HeroActions actions;

  /// 色块里的装饰图形（[Positioned]），超出部分裁掉。
  final Widget? decoration;

  @override
  State<BlockHeroPage> createState() => _BlockHeroPageState();
}

class _BlockHeroPageState extends State<BlockHeroPage> {
  final _heroKey = GlobalKey();
  double _heroHeight = 320;

  /// 顶部按钮已经离开色块。
  bool _past = false;

  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    // 色块滑出屏幕后会被回收，量不到就用上次的高度。
    _heroHeight = _heroKey.currentContext?.size?.height ?? _heroHeight;
    final past = n.metrics.pixels > _heroHeight - MediaQuery.paddingOf(context).top - 48;
    if (past != _past) setState(() => _past = past);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lightIcons = _past ? dark : widget.tone.on == Colors.white;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightIcons ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          children: [
            ScrollHideDock(
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: _onScroll,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 120),
                  children: [
                    Container(
                      key: _heroKey,
                      margin: isDesktop ? EdgeInsets.fromLTRB(12, math.max(top, 12), 12, 0) : null,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: widget.tone.of(context),
                        borderRadius: isDesktop
                            ? BorderRadius.circular(Radii.dock)
                            : const BorderRadius.vertical(bottom: Radius.circular(40)),
                      ),
                      child: Stack(
                        children: [
                          if (widget.decoration != null) widget.decoration!,
                          Padding(
                            padding: EdgeInsets.fromLTRB(Space.page, (isDesktop ? 0 : top) + 56, Space.page, 20),
                            child: SizedBox(width: double.infinity, child: widget.hero),
                          ),
                        ],
                      ),
                    ),
                    ...widget.children,
                  ],
                ),
              ),
            ),
            Positioned(
              top: isDesktop ? math.max(top, 12) + 4 : top + 4,
              left: isDesktop ? 20 : 12,
              right: isDesktop ? 20 : 12,
              child: HideOnScroll(
                child: Row(
                  children: widget.actions(_past ? c.textPrimary : widget.tone.on, _past ? c.surface : null),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 标题字号按长短定：中文算 2、拉丁字母算 1。短名字放大，长名字缩小，最多三行。
double heroTitleSize(String title) {
  var n = 0;
  for (final r in title.runes) {
    n += r > 0x2E80 ? 2 : 1;
  }
  if (n <= 10) return 42;
  if (n <= 20) return 35;
  if (n <= 40) return 29;
  return 24;
}

/// 并排的两个大按钮之一：外侧大圆角、内侧小圆角，拼成一条。按下时外侧也变方。
class HeroButton extends StatefulWidget {
  const HeroButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.textColor,
    required this.left,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color textColor;
  final bool left;
  final VoidCallback? onTap;

  @override
  State<HeroButton> createState() => _HeroButtonState();
}

class _HeroButtonState extends State<HeroButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final outer = Radius.circular(_down ? 14 : 27);
    const inner = Radius.circular(14);
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: Motion.state,
          curve: Motion.curve,
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius:
                BorderRadius.horizontal(left: widget.left ? outer : inner, right: widget.left ? inner : outer),
          ),
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 21, color: widget.textColor),
                  const SizedBox(width: 6),
                  Text(widget.label,
                      style: context.text.bodyLarge?.copyWith(color: widget.textColor, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
