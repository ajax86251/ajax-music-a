# Ajax Music — Flutter 本地音乐播放器

Local-first Android 音乐播放器，规格见 `../claude.md`，UI 原型见 `../ui-prototype/`。

## 当前状态（Phase 1–6 主线已完成）

| Phase | 内容 | 状态 |
|---|---|---|
| 1 | 项目骨架 / 三套主题 / 路由 / 底部导航 / AudioHandler / 播放控制 / Mini Player | ✅ |
| 2 | SAF 文件夹选择与权限持久化 / 原生元数据扫描 / Drift 数据库 / 歌曲/专辑/歌手 / 实时搜索 | ✅ |
| 3 | 收藏 / 最近播放（真实播放落库）/ 我的歌单 CRUD / 歌曲更多菜单 | ✅ |
| 4 | 沉浸式播放页：黑胶唱片 + 唱臂动画 + 唱片⇄歌词双模式 | ✅ |
| 5 | LRC Parser / 边车 .lrc 自动发现 / 歌词搜索（可插拔源）/ 手动选择 / 同步滚动 | ✅ |
| 6 | 音乐库统计页 / 性能优化 / 异常处理 / 测试补全 | ✅（Waveform 见下） |

## 技术要点

- **文件访问**：全程 Android SAF（`ACTION_OPEN_DOCUMENT_TREE` + `takePersistableUriPermission`），不申请存储权限；元数据由原生 `MediaMetadataRetriever` 直读 `content://` URI（`MainActivity.kt`）。
- **音频**：`just_audio` + `audio_service`（通知栏 / 锁屏 / 蓝牙媒体控制）+ `audio_session`，全局唯一 AudioHandler。
- **状态**：Riverpod；`positionStream` 仅播放页/歌词视图订阅（claude.md §33）。
- **数据**：Drift（songs / folders / playlists / playlist_songs / playback_history / lyrics），支持同一首歌并存本地 / 网络 / 手动歌词。
- **测试**：`flutter test`（LRC Parser / 状态模型 / 格式化工具）。

## 已记录的技术约束 / 待决策

1. **Waveform 延期**：`just_waveform` 按文件路径读取音频，无法直接解码 SAF `content://` URI；
   需要像元数据一样在原生层实现（MediaExtractor → PCM → 峰值采样）后再接入（claude.md §38 Phase 6）。
2. **恢复上次会话**：claude.md §43 标记为可选增强，默认未实现。

## 构建与运行

```bash
cd app
flutter pub get
dart run build_runner build   # 修改 Drift 表结构后执行
flutter analyze
flutter test
flutter build apk --release   # 产物：build/app/outputs/flutter-apk/app-release.apk
```

Windows 开发注意事项：项目在 D 盘、pub 缓存插件在 C 盘时，Kotlin 增量编译会因跨盘相对路径失败，
已在 `android/gradle.properties` 中关闭（`kotlin.incremental=false`）。

如需正式签名，可在 `android/key.properties` 配好 keystore；未配置时 release 会回退到 debug 签名，方便真机测试。
