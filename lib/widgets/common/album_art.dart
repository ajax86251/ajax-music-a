import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';

/// 专辑封面：优先加载本地 artwork 文件，缺失时用「渐变色 + 首字」占位
/// （Phase 4 接入真实 artwork 后，占位图作为兜底保留）
class AlbumArt extends StatelessWidget {
  const AlbumArt({
    super.key,
    required this.seed,
    this.artworkPath,
    this.size = 48,
    this.borderRadius = 12,
    this.fontSize,
  });

  final String seed;
  final String? artworkPath;
  final double size;
  final double borderRadius;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.coverGradientFor(seed),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Text(
        Formatters.firstChar(seed),
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize ?? size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final path = artworkPath;
    if (path == null || path.isEmpty) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
