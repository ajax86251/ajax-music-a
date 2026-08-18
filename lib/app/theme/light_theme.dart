import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// 浅色主题
abstract final class LightTheme {
  static ThemeData build() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: Brightness.light,
          surface: const Color(0xFFFFFFFF),
        ).copyWith(
          primary: const Color(0xFF0AA869),
          secondary: const Color(0xFF0A92B8),
          error: const Color(0xFFE5484D),
          surfaceContainerHighest: const Color(0xFFEEF1F6),
          outlineVariant: const Color(0xFFE3E7EF),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF4F6FA),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0x140AA869),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE3E7EF)),
        ),
      ),
      dividerColor: const Color(0xFFE3E7EF),
      iconTheme: const IconThemeData(color: Color(0xFF5C6573)),
    );
  }
}
