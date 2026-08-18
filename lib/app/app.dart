import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import '../audio/audio_controller.dart';
import '../features/settings/settings_controller.dart';

/// 应用根组件（claude.md §25 app/app.dart）
class AjaxMusicApp extends ConsumerStatefulWidget {
  const AjaxMusicApp({super.key});

  @override
  ConsumerState<AjaxMusicApp> createState() => _AjaxMusicAppState();
}

class _AjaxMusicAppState extends ConsumerState<AjaxMusicApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final settings = ref.read(settingsControllerProvider);
    if (settings.bgPlay) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      unawaited(ref.read(playerControllerProvider.notifier).pause());
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Ajax Music',
      debugShowCheckedModeBanner: false,
      // 三套主题统一由设置项决定（claude.md §22）
      theme: AppTheme.themeFor(settings.themeMode),
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
  }
}
