import 'package:flutter/material.dart';

import '../platform.dart';
import '../theme/block.dart';
import '../theme/tokens.dart';
import 'desktop_popup.dart';

/// 菜单里的一项。
class SheetAction {
  const SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.selected = false,
  });

  final IconData icon;
  final String label;

  /// 面板先关闭，再执行。
  final VoidCallback onTap;

  /// 取消订阅、删除等，用警示色。
  final bool destructive;

  /// 单选列表（排序、睡眠定时）里当前选中的一项，右侧打勾。
  final bool selected;
}

/// 操作面板：各处「更多」、排序、睡眠定时共用。手机上从底部弹出，电脑上是鼠标旁边的小菜单。
/// [immersive] 用在丰富模式的深色播放页上，面板也用深色。
Future<void> showActionSheet(
  BuildContext context, {
  String? title,
  required List<SheetAction> actions,
  bool immersive = false,
}) {
  final c = context.colors;
  final bg = immersive ? (c.block ? const Color(0xFF1F1A26) : const Color(0xFF17171A)) : (c.block ? c.bg : c.surface);
  final fg = immersive ? kPlayerText : c.textPrimary;
  final muted = immersive ? const Color(0x99F4F4F5) : c.textTertiary;
  final accent = immersive ? (c.block ? BlockTone.sun.light : kPlayerAccent) : c.accent;
  Widget list(BuildContext sheet, {double height = 52, double side = Space.page}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: EdgeInsets.fromLTRB(side, Space.s, side, Space.s),
                child: Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(color: muted, fontWeight: FontWeight.w600)),
              ),
            for (final a in actions)
              ListTile(
                minTileHeight: height,
                contentPadding: EdgeInsets.symmetric(horizontal: side),
                leading: Icon(a.icon, color: a.destructive ? c.danger : fg),
                title: Text(a.label,
                    style: context.text.bodyLarge?.copyWith(
                      color: a.destructive ? c.danger : fg,
                      fontWeight: a.selected ? FontWeight.w700 : FontWeight.w500,
                    )),
                trailing: a.selected ? Icon(Icons.check_rounded, color: accent) : null,
                onTap: () {
                  Navigator.pop(sheet);
                  a.onTap();
                },
              ),
          ],
        ),
      );
  // 电脑上从鼠标点的地方弹小菜单，不用整屏变暗、再把鼠标挪到底下。
  if (isDesktop) {
    return showPointerMenu(
      color: bg,
      radius: c.block ? 28 : 18,
      builder: (menu) => list(menu, height: 46, side: 20),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: bg,
    barrierColor: immersive ? const Color(0x8C080A0C) : null,
    isScrollControlled: true,
    shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(c.block ? 40 : Radii.sheet))),
    builder: (sheet) => SafeArea(child: list(sheet)),
  );
}
