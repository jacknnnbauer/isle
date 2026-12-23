import 'package:flutter/material.dart';

/// 设计规范值（与《开发交付说明》中的 Tokens 一一对应）。
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.bgSimple,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.divider,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.accentText,
    required this.danger,
    required this.segmentTrack,
    required this.glass,
    required this.glassBorder,
    required this.glassActive,
    required this.switchOff,
    this.block = false,
  });

  final Color bg;
  final Color bgSimple;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color divider;
  final Color accent;
  final Color onAccent;
  final Color accentTint;
  final Color accentText;
  final Color danger;
  final Color segmentTrack;
  final Color glass;
  final Color glassBorder;
  final Color glassActive;
  final Color switchOff;

  /// 「色块」外观：公共小组件据此换形状和配色。
  final bool block;

  static const light = AppColors(
    bg: Color(0xFFF7F7F5),
    bgSimple: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF111113),
    textSecondary: Color(0xFF5C5C63),
    textTertiary: Color(0xFF6B6B73),
    divider: Color(0xFFE8E8E4),
    accent: Color(0xFFC9461A),
    onAccent: Color(0xFFFFFFFF),
    accentTint: Color(0xFFFBEDE6),
    accentText: Color(0xFFA63A14),
    danger: Color(0xFFB42318),
    segmentTrack: Color(0xFFEDEDE9),
    glass: Color(0x6BFFFFFF), // rgba(255,255,255,.42)：液态玻璃要透
    glassBorder: Color(0xBFFFFFFF), // rgba(255,255,255,.75)
    glassActive: Color(0x12111113), // rgba(17,17,19,.07)
    switchOff: Color(0xFFD4D4CF),
  );

  static const dark = AppColors(
    bg: Color(0xFF0E0E10),
    bgSimple: Color(0xFF0E0E10),
    surface: Color(0xFF18181B),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFA1A1AA),
    textTertiary: Color(0xFFA1A1AA),
    divider: Color(0xFF2A2A2F),
    accent: Color(0xFFFF7A45),
    onAccent: Color(0xFF1A0E08),
    accentTint: Color(0x1FFF7A45),
    accentText: Color(0xFFFF7A45),
    danger: Color(0xFFF97066),
    segmentTrack: Color(0xFF222226),
    glass: Color(0x6B222226), // rgba(34,34,38,.42)
    glassBorder: Color(0x1AFFFFFF),
    glassActive: Color(0x17FFFFFF),
    switchOff: Color(0xFF3F3F46),
  );

  /// 「色块」外观：白底、墨色字，颜色交给 [BlockTone]。
  static const blockLight = AppColors(
    bg: Color(0xFFFFFFFF),
    bgSimple: Color(0xFFFFFFFF),
    surface: Color(0xFFF1EFEC),
    textPrimary: Color(0xFF17130F),
    textSecondary: Color(0xFF4E4943),
    textTertiary: Color(0xFF625C55),
    divider: Color(0xFFE6E2DD),
    accent: Color(0xFFFF5533),
    onAccent: Color(0xFF17130F),
    accentTint: Color(0xFFFFE4DC),
    accentText: Color(0xFFB5300F),
    danger: Color(0xFFB42318),
    segmentTrack: Color(0xFFE6E2DD),
    glass: Color(0xFF17130F),
    glassBorder: Color(0xFF17130F),
    glassActive: Color(0xFFFFD23F),
    switchOff: Color(0xFFC9C3BB),
    block: true,
  );

  static const blockDark = AppColors(
    bg: Color(0xFF131017),
    bgSimple: Color(0xFF131017),
    surface: Color(0xFF27222E),
    textPrimary: Color(0xFFFBF8F4),
    textSecondary: Color(0xFFC9C3CF),
    textTertiary: Color(0xFFABA4B3),
    divider: Color(0xFF332D3B),
    accent: Color(0xFFF24E2E),
    onAccent: Color(0xFF17130F),
    accentTint: Color(0x33F24E2E),
    accentText: Color(0xFFFF8A70),
    danger: Color(0xFFF97066),
    segmentTrack: Color(0xFF332D3B),
    glass: Color(0xFF3D3648),
    glassBorder: Color(0xFF3D3648),
    glassActive: Color(0xFFF2C530),
    switchOff: Color(0xFF544C60),
    block: true,
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return t < 0.5 ? this : other;
  }
}

/// 丰富模式播放页背景（取封面主色加深）。
const kPlayerBg = Color(0xFF1C2731);
const kPlayerText = Color(0xFFF4F4F5);
const kPlayerAccent = Color(0xFFFF7A45);

class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double page = 20;
  static const double pageSimple = 24;
  static const double xxl = 24;
  static const double section = 32;
  static const double minTap = 44;
}

class Radii {
  static const double small = 12;
  static const double button = 16;
  static const double cover = 20;
  static const double card = 24;
  static const double sheet = 28;
  static const double dock = 32;
}

class Motion {
  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);
  static const Duration tap = Duration(milliseconds: 120);
  static const Duration state = Duration(milliseconds: 220);
  static const Duration sheet = Duration(milliseconds: 280);
  static const Duration dock = Duration(milliseconds: 320);
  static const Duration player = Duration(milliseconds: 360);
}

class Shadows {
  static const card = [
    BoxShadow(color: Color(0x0A111113), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0D111113), blurRadius: 24, offset: Offset(0, 8)),
  ];
  static const floating = [
    BoxShadow(color: Color(0x1F111113), blurRadius: 30, offset: Offset(0, 10)),
  ];
  static const cover = [
    BoxShadow(color: Color(0x4D22303C), blurRadius: 48, offset: Offset(0, 24)),
  ];
}

extension AppThemeX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}
