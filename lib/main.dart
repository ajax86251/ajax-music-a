import 'dart:io';
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'app/app.dart';
import 'audio/audio_controller.dart';
import 'audio/audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final handler = await _initAudioHandler();

  runApp(
    ProviderScope(
      overrides: [audioHandlerProvider.overrideWithValue(handler)],
      child: const AjaxMusicApp(),
    ),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_requestNotificationPermission());
  });
}

/// Android 13+ 媒体通知运行时权限（claude.md §3.3 / §21）
/// 未授权则通知栏/锁屏无法显示媒体控制；<13 系统自动授予。
Future<void> _requestNotificationPermission() async {
  if (!Platform.isAndroid) return;
  final status = await Permission.notification.status;
  if (status.isGranted) return;
  await Permission.notification.request();
}

/// 初始化唯一的 AudioHandler（claude.md §20：独立于 UI 生命周期）
/// 非 Android 环境（如 Windows 调试）下 audio_service 不可用时回退为普通 Handler。
Future<AppAudioHandler> _initAudioHandler() async {
  try {
    return await AudioService.init(
      builder: () => AppAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.ajax.music.channel.audio',
        androidNotificationChannelName: '音乐播放',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (_) {
    final handler = AppAudioHandler();
    await handler.initAudioSession();
    return handler;
  }
}
