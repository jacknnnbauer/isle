import 'package:flutter/material.dart';

import 'app_mark.dart';

/// 用户头像。没登录（或没有名字）时就是缩小的应用图标 [AppMark]；
/// 登录后是封面画法：按 uid 从封面配色里固定挑一组底色 + 被裁切的大圆，左下是名字首字母。
class Avatar extends StatelessWidget {
  const Avatar({super.key, this.uid, this.name, this.size = 56});

  final String? uid;

  /// 用来取首字母：昵称或邮箱。
  final String? name;
  final double size;

  /// 与示例节目封面同一组配色（底色, 前景色）。
  static const palette = [
    (Color(0xFF22303C), Color(0xFFE9B872)),
    (Color(0xFF3E5C4B), Color(0xFFD9E4C8)),
    (Color(0xFFC9461A), Color(0xFFFBEDE6)),
    (Color(0xFF2F5D50), Color(0xFFDDE6E1)),
    (Color(0xFF5B4B8A), Color(0xFFEDE7FA)),
    (Color(0xFF7A3E2E), Color(0xFFE7DDCF)),
    (Color(0xFF3A2E14), Color(0xFFF2D16B)),
  ];

  /// 同一个 uid 在每台设备上都是同一组颜色（不用 String.hashCode，它不保证跨进程稳定）。
  static (Color, Color) colorsFor(String uid) {
    var h = 0;
    for (final u in uid.codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    return palette[h % palette.length];
  }

  /// 名字的第一个字（中文取第一个字，英文取大写首字母）；没有名字为 null。
  static String? initialOf(String? name) {
    final n = name?.trim() ?? '';
    if (n.isEmpty) return null;
    return n.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final id = uid ?? '', letter = initialOf(name);
    if (id.isEmpty || letter == null) return AppMark(size: size);
    final (bg, fg) = colorsFor(id);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AvatarPainter(bg, fg, letter),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.bg, this.fg, this.initial);
  final Color bg;
  final Color fg;
  final String initial;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.clipPath(Path()..addOval(Offset.zero & size));
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    // 大圆：圆心在右上角附近、直径 0.78，被边缘裁掉一部分。
    canvas.drawCircle(Offset(s * 0.86, s * 0.14), s * 0.39, Paint()..color = fg);

    final tp = TextPainter(
      text: TextSpan(
        text: initial,
        style: TextStyle(color: fg, fontSize: s * 0.42, fontWeight: FontWeight.w900, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(s * 0.38 - tp.width / 2, s * 0.64 - tp.height / 2));
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.bg != bg || old.fg != fg || old.initial != initial;
}
