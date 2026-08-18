import 'package:flutter/material.dart';

import 'dark_theme.dart';
import 'darker_theme.dart';
import 'light_theme.dart';

/// 主题模式（对应 claude.md §22：浅色 / 深色（默认）/ 暗色 AMOLED）
enum AppThemeMode {
  light('浅色主题', Icons.light_mode_outlined),
  dark('深色主题', Icons.dark_mode_outlined),
  darker('暗色主题', Icons.brightness_3_outlined);

  const AppThemeMode(this.label, this.icon);

  final String label;
  final IconData icon;

  ThemeMode get themeMode => switch (this) {
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark || AppThemeMode.darker => ThemeMode.dark,
  };
}

/// 主题统一入口：所有页面/组件必须通过这里取 ThemeData
abstract final class AppTheme {
  static ThemeData themeFor(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => LightTheme.build(),
    AppThemeMode.dark => DarkTheme.build(),
    AppThemeMode.darker => DarkerTheme.build(),
  };
}
