import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 通用返回按钮（claude.md UI 原则：全屏页必须可返回）
///
/// 能 pop 则 pop，否则回到兜底页面，避免直接打开全屏页时返回失效。
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.icon = Icons.arrow_back,
    this.fallbackLocation = '/home',
    this.tooltip = '返回',
  });

  final IconData icon;
  final String fallbackLocation;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(fallbackLocation);
        }
      },
    );
  }
}
