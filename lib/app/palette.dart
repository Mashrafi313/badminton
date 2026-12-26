import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

abstract final class Palette {
  static const ink = Color(0xFF0B1B2E);
  static const panel = Color(0xFF14304D);
  static const panelLight = Color(0xFF1F4569);
  static const lime = Color(0xFFC8F03C);
  static const orange = Color(0xFFFF7A2F);
  static const sky = Color(0xFF4CC3FF);
  static const gold = Color(0xFFFFCB45);
  static const violet = Color(0xFFC77DFF);
  static const red = Color(0xFFFF4F5E);
  static const text = Color(0xFFF5F9FF);
  static const muted = Color(0xFFA9BED4);
}

/// Built after the screen size is known, so default sizes scale as well.
ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Palette.lime,
      onPrimary: Palette.ink,
      surface: Palette.panel,
      onSurface: Palette.text,
    ),
    scaffoldBackgroundColor: Palette.ink,
  );
  return base.copyWith(
    textTheme: Typography.englishLike2021
        .merge(base.textTheme)
        .apply(
          fontSizeFactor: 1.sp,
          bodyColor: Palette.text,
          displayColor: Palette.text,
        ),
    iconTheme: base.iconTheme.copyWith(size: 24.r),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(iconSize: 24.r),
    ),
  );
}
