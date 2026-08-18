import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// 深色主题（默认）
abstract final class DarkTheme {
  static ThemeData build() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: Brightness.dark,
          surface: const Color(0xFF14171D),
        ).copyWith(
          primary: AppColors.brand,
          secondary: AppColors.brandDeep,
          error: AppColors.danger,
          surfaceContainerHighest: const Color(0xFF222733),
          outlineVariant: const Color(0xFF272D39),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0F1115),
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
        backgroundColor: Color(0xCC14171D),
        indicatorColor: Color(0x332FD77E),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1A1E26),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF272D39)),
        ),
      ),
      dividerColor: const Color(0xFF272D39),
      iconTheme: const IconThemeData(color: Color(0xFF9AA3B2)),
    );
  }
}
