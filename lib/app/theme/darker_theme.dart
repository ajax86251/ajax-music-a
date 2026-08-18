import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// 暗色 / AMOLED 主题（纯黑省电）
abstract final class DarkerTheme {
  static ThemeData build() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.brand,
          brightness: Brightness.dark,
          surface: const Color(0xFF000000),
        ).copyWith(
          primary: AppColors.brand,
          secondary: AppColors.brandDeep,
          error: AppColors.danger,
          surfaceContainerHighest: const Color(0xFF17171D),
          outlineVariant: const Color(0xFF1F1F26),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF000000),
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
        backgroundColor: Color(0xF0000000),
        indicatorColor: Color(0x332FD77E),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF0D0D11),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF1F1F26)),
        ),
      ),
      dividerColor: const Color(0xFF1F1F26),
      iconTheme: const IconThemeData(color: Color(0xFF99A2B2)),
    );
  }
}
