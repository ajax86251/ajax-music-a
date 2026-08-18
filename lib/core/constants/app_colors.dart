import 'package:flutter/material.dart';

/// 品牌色与跨主题常量（对应 claude.md §22：颜色集中管理，不在 Widget 内硬编码）
abstract final class AppColors {
  // 品牌主色（渐变绿，参考酷狗）
  static const Color brand = Color(0xFF2FD77E);
  static const Color brandDeep = Color(0xFF19B7CF);
  static const Color brandGradientTop = Color(0xFF2FD77E);
  static const Color brandGradientBottom = Color(0xFF19B7CF);

  // 强调色
  static const Color favorite = Color(0xFFFF4D6D); // 收藏/喜欢
  static const Color danger = Color(0xFFFF5A6E);

  // 封面占位渐变池（Phase 4 接入真实 artwork 后仅作兜底）
  static const List<List<Color>> coverGradients = [
    [Color(0xFF4568DC), Color(0xFFB06AB3)],
    [Color(0xFFF857A6), Color(0xFFFF5858)],
    [Color(0xFF11998E), Color(0xFF38EF7D)],
    [Color(0xFFF2994A), Color(0xFFF2C94C)],
    [Color(0xFF00C6FF), Color(0xFF0072FF)],
    [Color(0xFF6441A5), Color(0xFF2A0845)],
    [Color(0xFFFC4A1A), Color(0xFFF7B733)],
    [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
  ];

  static List<Color> coverGradientFor(String seed) {
    final hash = seed.hashCode.abs();
    return coverGradients[hash % coverGradients.length];
  }
}
