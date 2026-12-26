import 'package:flutter/material.dart';

import '../theme/block.dart';
import 'block_shapes.dart';

/// 应用图标「浮岛」：蓝底，黄色花边从白色波浪里露出一半。
/// 花边是岛，波浪是海，也是播放时的进度线。素材 `assets/icon/` 用的是同一组数值，改这里要一起重新出图。
class AppMark extends StatelessWidget {
  const AppMark({super.key, required this.size, this.radius, this.background});

  final double size;

  /// 圆角；不传就是圆形。
  final double? radius;

  /// 底色，默认品牌蓝。放在同色的卡片上时换一个。
  final Color? background;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius ?? size / 2),
        child: CustomPaint(size: Size.square(size), painter: _MarkPainter(background ?? BlockTone.blue.light)),
      );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.background);
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    // 以下按 100×100 画。
    canvas.scale(size.width / 100);
    final wave = Path()..moveTo(-10, 68);
    for (var i = 0; i < 6; i++) {
      wave.relativeQuadraticBezierTo(10, i.isEven ? -13 : 13, 20, 0);
    }
    final above = Path.from(wave)
      ..lineTo(110, -10)
      ..lineTo(-10, -10)
      ..close();
    canvas.save();
    canvas.clipPath(above);
    canvas.drawPath(
        flowerPath(const Size.square(76)).shift(const Offset(12, 25)), Paint()..color = BlockTone.sun.light);
    canvas.restore();
    canvas.drawPath(
      wave,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.background != background;
}
