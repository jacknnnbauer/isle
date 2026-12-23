import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// 液态玻璃容器（仿 iOS 26）：轻模糊 + 提饱和，让背后的颜色透上来；
/// 淡色填充；边缘一圈随光照方向变化的高光，顶部一层内反光。
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = Radii.dock,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;

  /// 先模糊再提饱和：比单纯毛玻璃更「透」，背后的封面颜色会被放大出来。
  static final backdrop = ImageFilter.compose(
    outer: const ColorFilter.matrix(_saturate),
    inner: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
  );

  // 饱和度 ×1.5 的颜色矩阵（Rec.709 亮度权重）。
  static const _saturate = <double>[
    1.39, -0.36, -0.04, 0, 0, //
    -0.11, 1.14, -0.04, 0, 0, //
    -0.11, -0.36, 1.46, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(radius);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(borderRadius: r, boxShadow: Shadows.floating),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: backdrop,
          child: CustomPaint(
            foregroundPainter: GlassRimPainter(radius: radius, dark: dark),
            child: Container(
              padding: padding,
              color: c.glass,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 玻璃边缘：左上和右下两处高光（光从左上照进来，在右下内壁再反射一次），
/// 外加顶部内反光。底栏的透镜也用它。
class GlassRimPainter extends CustomPainter {
  GlassRimPainter({required this.radius, required this.dark, this.strength = 1});

  final double radius;
  final bool dark;

  /// 0 不画，1 正常；透镜按提起程度渐显。
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));
    final peak = (dark ? 0.55 : 0.95) * strength;
    final low = (dark ? 0.06 : 0.18) * strength;
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: peak),
          Colors.white.withValues(alpha: low),
          Colors.white.withValues(alpha: low),
          Colors.white.withValues(alpha: peak * 0.7),
        ],
        stops: const [0, 0.35, 0.65, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, rim);
    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withValues(alpha: (dark ? 0.08 : 0.22) * strength), Colors.white.withValues(alpha: 0)],
        stops: const [0, 0.5],
      ).createShader(rect);
    canvas.drawRRect(rr, sheen);
  }

  @override
  bool shouldRepaint(GlassRimPainter old) => old.radius != radius || old.dark != dark || old.strength != strength;
}
