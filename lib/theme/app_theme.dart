import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/motion.dart';
import 'block.dart';
import 'tokens.dart';

TextStyle _t(double size, FontWeight weight, double lineHeight) {
  return GoogleFonts.plusJakartaSans(
    fontSize: size,
    fontWeight: weight,
    height: lineHeight / size,
  ).copyWith(
    fontFamilyFallback: [GoogleFonts.notoSansSc().fontFamily ?? 'Noto Sans SC'],
  );
}

ThemeData buildTheme(Brightness brightness, {bool block = false}) {
  final dark = brightness == Brightness.dark;
  final c = block ? (dark ? AppColors.blockDark : AppColors.blockLight) : (dark ? AppColors.dark : AppColors.light);
  // 色块外观的标题统一换成特粗大字，正文不变。
  TextStyle h(double size, FontWeight weight, double line) =>
      block ? blockText(size, height: line / size) : _t(size, weight, line);

  final textTheme = TextTheme(
    displaySmall: h(34, FontWeight.w900, 42), // display
    headlineLarge: h(32, FontWeight.w800, 40), // large title
    headlineMedium: h(28, FontWeight.w700, 36), // large title (simple)
    titleLarge: h(22, FontWeight.w800, 30), // title
    titleMedium: h(20, FontWeight.w800, 28), // headline
    titleSmall: h(17, FontWeight.w700, 24),
    bodyLarge: _t(16, FontWeight.w400, 24),
    bodyMedium: _t(15, FontWeight.w400, 24),
    labelLarge: _t(14, FontWeight.w600, 21), // callout
    bodySmall: _t(13, FontWeight.w500, 18), // caption
    labelSmall: _t(11, FontWeight.w600, 16),
  ).apply(bodyColor: c.textPrimary, displayColor: c.textPrimary);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: c.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
    ).copyWith(
      primary: c.accent,
      onPrimary: c.onAccent,
      surface: c.surface,
      onSurface: c.textPrimary,
    ),
    textTheme: textTheme,
    dividerColor: c.divider,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [c],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: DesktopPageTransitions(),
    }),
  );
}
