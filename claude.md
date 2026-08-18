# Flutter 本地音乐播放器

> Local-first Android 音乐播放器 · 项目规格与开发约束文档
> UI 参考：`ui-prototype/`（网页版 UI 原型；页面结构与交互可以原型为准调整，但功能必须保留）

## 1. 项目定位

这是一个基于 Flutter 开发的 Android 本地音乐播放器。

核心定位：

- 只播放用户设备上的本地音乐文件
- 用户主动选择音乐文件夹进行导入
- 不进行全盘自动扫描
- 支持多个音乐文件夹
- 建立本地音乐库
- 支持歌曲、专辑、歌手、收藏、最近播放、播放队列
- 支持用户自定义歌单
- 支持歌词自动搜索和手动选择歌词
- 支持后台播放
- 支持 Android 通知栏与系统媒体中心（锁屏 / 蓝牙）媒体控制
- 支持沉浸式播放页面
- 支持黑胶唱片旋转动画
- 支持歌词滚动模式
- 支持浅色 / 深色 / 暗色（AMOLED）三套主题，默认深色
- 强调流畅、简洁、现代的音乐播放器体验

本项目不是在线音乐播放器，不需要任何服务器端服务；除歌词搜索外，全部功能离线可用。

---

# 2. 核心设计原则

## 2.1 本地音乐优先

所有核心音乐数据都来自用户设备上的本地音乐文件。

不要设计：

- 在线音乐播放
- 在线音乐库
- 云端音乐同步
- 用户账号系统
- 在线音乐推荐

歌词搜索属于辅助在线功能，不属于音乐播放本身。

---

## 2.2 不进行全盘扫描

这是项目的重要设计原则。

用户必须主动选择一个或多个音乐文件夹。

例如：

```text
/storage/emulated/0/Music
/storage/emulated/0/Download/Music
/storage/emulated/0/MyMusic
```

用户选择文件夹后：

```text
用户选择文件夹
        ↓
扫描该文件夹
        ↓
识别支持的音频文件
        ↓
读取 Metadata
        ↓
加入本地音乐库
```

不要启动时自动扫描整个 Android 文件系统。

不要扫描：

```text
/storage/emulated/0/
```

作为整个音乐库。

实现说明：目录访问一律基于 Android SAF（Storage Access Framework），见 §3.1 与 §41；不要用 MediaStore 全库索引替代"用户主动选目录"这一步（技术栈冲突说明见 §24）。

---

# 3. 音乐文件导入

需要实现：

## 3.1 添加音乐文件夹

用户点击「添加音乐文件夹」→ 打开系统文件夹选择器 → 用户选择目录 → 增量扫描并入库。

实现细节（Android 11+ 作用域存储）：

1. 使用 SAF `ACTION_OPEN_DOCUMENT_TREE` 打开系统目录选择器；
2. 通过 `DocumentFile` 递归遍历所选目录，识别支持的音频格式（§4）；
3. 申请并保存 `takePersistableUriPermission()`，保证重启后仍可访问（§3.4）；
4. 将文件夹记录（uri + 展示路径）与歌曲索引写入本地数据库；
5. 该目录下的同名 `.lrc` 边车歌词文件一并发现（§13.3）。

保存的文件夹记录示例：

```text
我的音乐
├── 周杰伦
├── Taylor Swift
└── Ethiopian Music
```

---

## 3.2 已添加文件夹

设置或音乐库页面需要显示：

```text
已添加的文件夹

Music
/storage/emulated/0/Music

Download Music
/storage/emulated/0/Download/Music
```

每个文件夹可以：

- 查看路径
- 查看包含歌曲数量
- 重新扫描
- 删除文件夹

删除文件夹时：

**只从音乐库中移除该文件夹的数据，不删除用户实际音乐文件。**

必须明确区分：

```text
从音乐库移除
```

和：

```text
从设备删除文件
```

默认绝对不能删除用户的原始音乐文件。

文件夹记录中必须保存 SAF `content://` URI（实际访问凭据）；`/storage/emulated/0/...` 路径仅用于展示，不保证可直接访问（见 §26 Folder 模型）。

---

## 3.3 平台支持与权限

- 支持范围：Android 8.0+（minSdk 26），targetSdk 34（跟随最新稳定版）；
- 应用走 SAF 目录授权，**不申请** `MANAGE_EXTERNAL_STORAGE`；
- 首版也**不申请** `READ_MEDIA_AUDIO`（仅当未来增加"从系统媒体库导入"入口时才需要）；
- 需要申请的权限：
  - `FOREGROUND_SERVICE`（含 `android:foregroundServiceType="mediaPlayback"`）
  - `POST_NOTIFICATIONS`（Android 13+ 运行时申请，用于媒体通知）
  - `WAKE_LOCK`（后台播放）
- 明确：本应用不是"媒体文件管理器"，不做全盘文件浏览。

## 3.4 SAF 权限持久化（关键）

- 添加文件夹时立即调用 `takePersistableUriPermission()`；
- 每次启动与每次「重新扫描」前校验权限；权限失效（用户撤销）时在「已添加文件夹」页提示重新授权，**不得静默失败**；
- 用户可随时「移除文件夹」（只清索引与撤销权限，不删设备文件，见 §28）。

---

# 4. 支持的音乐格式

优先支持：

- MP3
- FLAC
- WAV
- M4A
- AAC
- OGG

具体播放能力以 just_audio 和 Android 平台实际支持情况为准。

文件导入时应该读取：

- 文件路径
- 文件名
- 标题
- Artist
- Album
- Album Artist
- Genre
- Track Number
- Disc Number
- Duration
- Artwork
- File Size
- Modified Time
- 同名 `.lrc` 边车歌词文件（若存在，见 §13.3）

---

# 5. 音乐库

主界面应该提供清晰的音乐库入口。

建议结构：

```text
音乐
├── 全部歌曲
├── 我喜欢的音乐
├── 最近播放
├── 播放队列（当前播放，即"正在播放"页，见 §9）
├── 我的歌单
└── 已添加文件夹
```

可以根据最终 UI 设计调整名称，但功能必须保留。

---

# 6. 全部歌曲

显示所有已经导入音乐库的歌曲。

支持：

- 歌曲列表
- 专辑封面
- 歌曲名称
- 歌手
- 专辑
- 时长

支持：

- 播放
- 添加到队列
- 添加到歌单
- 收藏
- 搜索
- 删除音乐库记录

默认不要删除本地文件。

---

# 7. 我喜欢的音乐

用户点击收藏按钮后：

```text
Favorite = true
```

歌曲自动进入：

```text
我喜欢的音乐
```

支持：

- 播放
- 取消喜欢
- 添加到歌单
- 添加到播放队列

收藏状态必须持久化到本地数据库。

---

# 8. 最近播放

记录用户真实播放过的歌曲（播放统计口径见 §30）。

数据保存在 `PlaybackHistory` 表（与 §26 模型一致）：

```text
id
songId
playedAt
position（本次播放结束时的进度，可选）
```

`playCount` 与 `lastPlayed` 属于 Song 表字段，不在此表重复存储（见 §26 / §30）。

默认按照：

```text
playedAt DESC（最近播放时间倒序）
```

排列。

可以限制最近播放记录数量，例如保存最近 100～500 首。

---

# 9. 正在播放（播放队列）

提供独立的「播放队列 / 正在播放」页面（音乐库中的"播放队列"入口即进入本页，见 §5）。

显示当前播放队列：

```text
当前歌曲
↓
下一首
↓
下一首
↓
...
```

支持：

- 拖动调整顺序
- 删除队列歌曲
- 清空队列
- 点击歌曲立即播放
- 显示当前正在播放歌曲

播放队列由 AudioHandler 统一管理（§19），属于**会话级状态**：默认 App 重启后清空；若后续实现「恢复上次会话」（见 §43），才需要持久化队列来源与播放位置。

---

# 10. 我的歌单

用户可以创建自己的歌单。

必须支持：

- 新建歌单
- 修改歌单名称
- 删除歌单
- 添加歌曲
- 从歌单删除歌曲
- 查看歌单歌曲
- 播放歌单
- 将歌单加入播放队列

数据结构：

```text
playlists
playlist_songs
```

删除歌单：

**不能删除实际音乐文件。**

---

# 11. 搜索

必须提供全局歌曲搜索。

搜索范围至少包括：

- 歌曲名称
- 歌手
- 专辑
- 专辑艺术家
- 文件名

支持实时搜索或输入完成后搜索。

搜索结果应该尽量快速。

不要在搜索时重新扫描磁盘。

应该搜索已经建立的本地数据库。

---

# 12. 音乐库统计

需要提供音乐库统计信息。

至少包括：

```text
歌曲总数
专辑总数
歌手总数
曲库总时长（所有歌曲 duration 之和，非实际收听时长）
音乐文件占用空间
已添加文件夹数量
```

例如：

```text
音乐库

1,286 首歌曲
126 张专辑
87 位歌手

总时长
86 小时 42 分钟

占用空间
8.64 GB

音乐文件夹
5 个
```

统计数据来自本地数据库（实现口径与字段定义见 §31）。

不要每次打开页面都重新扫描整个文件系统。

---

# 13. 歌词系统

歌词搜索是本应用**唯一允许联网**的功能，核心播放链路不得依赖网络。

- 歌词 API（可插拔 `LyricsSource` 接口，见 §24）：
  - **Primary：LRCLIB**（https://lrclib.net/api，优先返回带时间轴的 LRC 歌词）
  - **Fallback：lyrics.ovh**（https://api.lyrics.ovh/v1/{artist}/{title}，仅纯文本歌词，用于 LRCLIB 无结果/失败时兜底）
- 歌词要求：
  - 优先使用同步歌词（LRC 带时间戳）；
  - 搜索条件：歌曲名称 + 歌手 + 专辑 + 时长（时长用于匹配与置信度判断）；
  - **不盲目接受第一个搜索结果**：自动匹配不确定时必须展示多个候选；
  - 允许用户手动选择歌词结果；
  - 所选歌词**本地缓存**（数据库 Lyrics 表）；
  - **用户手动选择的歌词优先级高于自动获取**（手动 > 本地 .lrc > 自动）；
  - **歌词 API 失败绝不影响本地音频播放**（异步、静默降级，见 §32）；
  - **正常音乐播放不要求网络**（离线可完整使用除歌词搜索外的所有功能）。
- 触发时机：进入播放页后自动搜索（可在设置中关闭）；用户也可随时手动「搜索歌词」；
- 匹配依据：歌曲名称 + 歌手 + 专辑；
- 离线 / 搜索失败：提示「网络不可用 / 未找到歌词」，绝不影响本地播放（§32）。

用户进入歌曲播放页面后，可以：

```text
自动搜索歌词
```

歌词搜索应该根据：

```text
歌曲名称
歌手
专辑
```

进行匹配。

---

## 13.1 自动歌词搜索

自动搜索结果不能直接认为一定正确。

必须显示搜索结果供用户确认。

例如：

```text
搜索歌词

歌曲：
Shape of You

搜索结果：

○ Shape of You - Ed Sheeran
○ Shape of You - Ed Sheeran (Live)
○ Shape of You - Ed Sheeran (Acoustic)
```

用户可以手动选择正确歌词。

---

## 13.2 手动选择歌词

必须支持：

```text
重新搜索歌词
```

并显示多个搜索结果。

用户选择后：

```text
保存歌词
```

以后优先使用用户已经选择的歌词。

---

## 13.3 歌词优先级

歌词读取优先级：

```text
用户手动选择并保存的歌词（数据库 Lyrics 表，isUserSelected = true）
        ↓
本地歌词文件（音频同目录同名 .lrc 边车文件，扫描时发现）
        ↓
自动搜索歌词（结果缓存到数据库，source = auto）
        ↓
无歌词
```

- 用户手动选择并保存的歌词，后续自动搜索**不得覆盖**；
- "本地歌词文件"指与音频同目录同名的 `.lrc` 边车文件（如 `晴天.mp3` ↔ `晴天.lrc`），由扫描流程一并发现（§4 / §27）；
- 自动搜索缓存可被「重新搜索歌词」替换，但优先级永远低于手动选择。

---

# 14. LRC 歌词

首版只支持 LRC 格式（后续如需 Enhanced LRC / KRC 等再扩展；解析器保持可扩展，不硬编码格式）。

歌词模型：

```dart
class LyricLine {
  final Duration timestamp;
  final String text;
}
```

歌词解析：

```text
LRC
 ↓
LrcParser
 ↓
List<LyricLine>
 ↓
LyricController
 ↓
Lyrics UI
```

歌词必须根据：

```text
Audio Position
```

实时同步。

当前歌词应该高亮。

歌词列表自动滚动。

---

# 15. 播放器页面

播放页面是整个应用的核心页面。

需要显示：

```text
专辑封面 / 黑胶唱片

歌曲名称
歌手
专辑信息

播放进度
当前时间 / 总时间

上一首
播放 / 暂停
下一首

喜欢
歌词
播放队列
更多操作
```

---

# 16. 沉浸式播放页面

播放页面应该提供沉浸式设计。

核心视觉元素：

```text
黑胶唱片
唱臂
专辑封面
背景
歌曲信息
播放控制
```

整体风格参考现代音乐播放器，而不是传统 Android Media Player。

---

# 17. 黑胶唱片动画

不要依赖大型第三方 Vinyl UI Framework。

使用 Flutter 原生动画实现。

核心：

```text
AnimationController
+
Transform.rotate
```

播放时：

```text
唱片旋转
唱臂下降
```

暂停时：

```text
唱片停止
唱臂抬起
```

继续播放：

```text
唱片继续旋转
唱臂下降
```

动画必须平滑。

不要因为 Flutter Widget rebuild 而重新初始化旋转动画。

---

# 18. 唱片 / 歌词双模式

播放页面存在两个主要视觉模式：

```text
唱片模式
歌词模式
```

默认：

```text
唱片模式
```

用户点击唱片区域：

```text
唱片模式
        ↓
歌词模式
```

歌词模式显示：

```text
滚动歌词
```

用户点击歌词区域：

```text
歌词模式
        ↓
唱片模式
```

因此：

```text
点击唱片 → 显示歌词
点击歌词 → 显示唱片
```

切换应该使用平滑动画。

例如：

```text
Fade
Scale
Slide
```

但不要让复杂动画影响音频播放。

---

# 19. 播放控制

核心播放功能：

- Play
- Pause
- Previous
- Next
- Seek
- Shuffle
- Repeat
- Queue
- Favorite

需要支持：

```text
单曲循环
列表循环
随机播放
```

播放队列必须由 AudioHandler 统一管理。

---

# 20. 后台播放

使用：

```text
just_audio
+
audio_service
+
audio_session
```

支持：

- Android 后台播放
- 锁屏控制
- 通知栏控制
- Play
- Pause
- Next
- Previous
- Seek
- 当前歌曲名称
- 歌手
- 专辑封面
- 耳机按键
- 蓝牙媒体控制

应用进入后台后，音乐不能因为 Flutter UI 页面销毁而停止。

AudioHandler 必须独立于 UI 生命周期。

---

# 21. Android 通知栏 / 系统媒体中心

需要提供 Android 系统媒体控制（MediaSession / 媒体通知）。

通知栏媒体卡片应该显示：

```text
专辑封面
歌曲名称
歌手

上一首
播放/暂停
下一首
```

如果 Android 系统支持相应媒体控制，还应正确提供：

- 锁屏媒体控制
- 蓝牙设备媒体控制
- 系统媒体中心

---

# 22. 主题

应用支持三套主题（与 §1 保持一致）：

```text
浅色主题 Light（明亮）
深色主题 Dark（默认）
暗色主题 Darker / AMOLED（纯黑省电）
```

主题必须统一管理，使用 `ThemeData + ColorScheme` 定义，颜色集中在主题配置中（`app/theme/`，见 §25），**不要在 Widget 内大量硬编码颜色**。

```text
AppTheme
├── light_theme.dart
├── dark_theme.dart
└── darker_theme.dart
```

- 默认主题：深色（Dark）；
- 所有页面必须支持**实时**主题切换（切换不重启 App）；
- 黑胶唱片、歌词、自定义绘制组件等必须从主题取色。

---

# 23. UI 设计原则

整体设计方向：

```text
现代
简洁
沉浸
音乐感
```

重点页面：

```text
首页
音乐库
歌曲列表
专辑
歌手
我的歌单
最近播放
正在播放
歌词
播放页面
设置
```

避免：

- 过度使用卡片
- 过多边框
- 大量颜色
- 复杂阴影
- 信息密度过高
- Android 默认设置页面式设计

---

# 24. 推荐技术栈

## UI

```text
Flutter
Material 3
Custom Widgets
CustomPainter
```

## 状态管理

```text
flutter_riverpod
```

## 路由

```text
go_router
```

## 音频

```text
just_audio
```

## 后台播放

```text
audio_service
audio_session
```

## 文件 / 目录访问

```text
Android SAF（ACTION_OPEN_DOCUMENT_TREE + DocumentFile + takePersistableUriPermission）
```

## 本地音乐查询（可选，后续阶段）

```text
on_audio_query（仅用于可选的「从系统媒体库导入」入口；
               不得替代"用户主动选择文件夹"的导入方式，见 §2.2 / §3.1）
```

## 本地数据库

```text
Drift
SQLite
drift_flutter
```

## UI 动画

```text
flutter_animate
```

## 波形

```text
just_waveform
```

## 歌词

```text
自研 LRC Parser
```

## 黑胶唱片

```text
Flutter AnimationController
Transform.rotate
CustomPainter
```

---

# 25. 推荐项目结构

```text
lib/
├── app/
│   ├── app.dart
│   ├── router.dart
│   └── theme/
│       ├── app_theme.dart
│       ├── dark_theme.dart
│       └── darker_theme.dart
│
├── core/
│   ├── constants/
│   ├── extensions/
│   ├── utils/
│   └── services/
│
├── data/
│   ├── database/
│   │   ├── app_database.dart
│   │   └── tables/
│   │
│   ├── models/
│   ├── repositories/
│   └── sources/
│
├── audio/
│   ├── audio_handler.dart
│   ├── audio_controller.dart
│   ├── audio_state.dart
│   └── queue_manager.dart
│
├── features/
│   ├── home/
│   ├── library/
│   ├── songs/
│   ├── albums/
│   ├── artists/
│   ├── favorites/
│   ├── recent/
│   ├── queue/
│   ├── playlists/
│   ├── folders/
│   ├── search/
│   ├── lyrics/
│   ├── player/
│   └── settings/
│
├── widgets/
│   ├── common/
│   ├── album_art/
│   ├── song_list/
│   ├── mini_player/
│   ├── vinyl_player/
│   │   ├── vinyl_record.dart
│   │   ├── tonearm.dart
│   │   └── vinyl_player.dart
│   ├── lyrics/
│   └── waveform/
│
└── main.dart
```

---

# 26. 数据模型

核心 Song 模型至少包含：

```text
id
path
fileName
title
artist
album
albumArtist
genre
trackNumber
discNumber
duration
fileSize
artwork
dateAdded
dateModified
lastPlayed
playCount
isFavorite
```

Folder 模型：

```text
id
uri（SAF content:// URI，实际访问凭据，必填）
path（展示用路径文本，如 /storage/emulated/0/Music；仅展示，不保证可访问）
name
dateAdded
lastScanned
songCount
```

Playlist 模型：

```text
id
name
createdAt
updatedAt
```

PlaylistSong：

```text
playlistId
songId
sortOrder
addedAt
```

PlaybackHistory：

```text
id
songId
playedAt
position
```

Lyrics：

```text
id
songId
source
content
language
createdAt
updatedAt
isUserSelected
```

---

# 27. 音乐扫描机制

扫描必须是增量式的。

用户添加文件夹：

```text
Folder
 ↓
Scan（先校验 SAF 权限，见 §3.4）
 ↓
Find supported audio files + 同名 .lrc 边车文件
 ↓
Compare with database
 ↓
Add new files
 ↓
Update changed files
 ↓
Remove missing files from library
```

不要每次启动 App 都完整重新扫描。

用户可以手动：

```text
重新扫描
```

某一个文件夹。

---

# 28. 文件删除处理

必须区分三个概念：

### 从播放列表删除

只删除 PlaylistSong。

### 从音乐库移除

删除数据库中的歌曲记录。

### 删除设备文件

真正删除用户文件。

默认：

**App 不应该因为用户执行“从音乐库移除”而删除设备上的音乐文件。**

如果以后提供“删除文件”功能，必须进行二次确认。

---

# 29. 搜索性能

搜索必须使用数据库。

禁止：

```text
用户输入关键字
↓
扫描文件夹
↓
读取 Metadata
```

正确：

```text
用户输入关键字
↓
Drift SQLite
↓
查询本地索引
↓
显示结果
```

---

# 30. 播放量统计

每次歌曲真正开始播放后记录：

```text
playCount += 1
lastPlayed = currentTime
```

不要在用户只是点击歌曲但还没有真正开始播放时增加播放次数。

最近播放应该根据真实播放行为记录。

---

# 31. 音乐库统计

统计：

```text
歌曲总数
专辑总数
歌手总数
曲库总时长
文件总大小
文件夹数量
```

其中：

```text
曲库总时长
=
所有歌曲 duration 总和（非实际收听时长）
```

```text
占用空间
=
所有音乐文件 size 总和
```

优先从数据库统计，不要每次重新读取文件。（页面展示需求见 §12）

---

# 32. 错误处理

必须考虑：

- 文件不存在
- 文件被移动
- 文件被删除
- 音频格式无法播放
- 文件权限失效
- 文件夹权限失效
- 歌词搜索失败
- 网络不可用
- 歌词结果为空
- 数据库异常
- 音频解码失败
- SAF 文件夹权限被用户撤销（提示重新授权，见 §3.4）
- 歌词源不可用 / 返回空结果（不影响播放）

网络歌词功能失败不能影响本地音乐播放。

例如：

```text
歌词搜索失败
```

不应该导致：

```text
播放器停止
```

---

# 33. 性能要求

重点保证：

- 启动速度
- 歌曲列表滚动
- 专辑封面加载
- 播放页面动画
- 黑胶唱片旋转
- 歌词滚动
- 播放进度更新

避免整个页面订阅高频的：

```text
positionStream
```

只有真正需要播放进度的 Widget 才订阅播放进度。

例如：

```text
ProgressBar
Lyrics
CurrentTime
```

可以监听 position。

首页、歌曲列表、设置页面等不应该因为播放进度变化而 rebuild。

---

# 34. 状态管理原则

Riverpod 是唯一的应用状态管理方案。

核心 Provider 可以包括：

```text
audioProvider
currentSongProvider
playbackStateProvider
queueProvider
libraryProvider
songsProvider
albumsProvider
artistsProvider
favoriteSongsProvider
recentSongsProvider
playlistProvider
folderProvider
lyricsProvider
searchProvider
themeProvider
settingsProvider
```

UI 不应该直接访问：

```text
AudioPlayer
Database
FileSystem
```

应该通过 Provider / Repository / Service 访问。

---

# 35. Audio 架构

推荐：

```text
                 Flutter UI
                     │
                     ▼
                Riverpod
                     │
          ┌──────────┴──────────┐
          ▼                     ▼
    Library Repository      Audio Controller
          │                     │
          ▼                     ▼
       Drift DB            AudioHandler
                                │
                                ▼
                           just_audio
                                │
                                ▼
                         Android Audio
```

UI 与 AudioPlayer 解耦。

不要在多个页面创建多个 AudioPlayer。

整个 App 应该只有一个核心播放器实例。

---

# 36. 播放页面架构

```text
PlayerScreen
│
├── PlayerBackground
│
├── Vinyl / Lyrics Switcher
│   │
│   ├── VinylView
│   │   ├── VinylRecord
│   │   └── Tonearm
│   │
│   └── LyricsView
│
├── SongInfo
│   ├── SongTitle
│   ├── Artist
│   └── Album
│
├── ProgressBar
│
├── PlaybackControls
│   ├── Previous
│   ├── PlayPause
│   └── Next
│
└── AdditionalControls
    ├── Favorite
    ├── Queue
    └── More
```

---

# 37. Mini Player

在非播放页面底部可以显示 Mini Player。

显示：

```text
专辑封面
歌曲名称
歌手
播放 / 暂停
```

点击 Mini Player：

```text
打开完整 PlayerScreen
```

Mini Player 不应该自己创建播放器。

必须读取统一的 Audio State。

---

# 38. 开发优先级

不要一开始同时开发所有功能。

优先级标记：**Phase 1–2 = P0（首版必须）**，Phase 3–4 = P1（重要），Phase 5–6 = P2（增强）。每个 Phase 完成、可验证后再进入下一个。

推荐按照以下顺序：

## Phase 1 — 播放核心

```text
Flutter 项目
↓
主题
↓
基础 UI
↓
just_audio
↓
AudioHandler
↓
Play / Pause / Next / Previous
```

## Phase 2 — 音乐库

```text
SAF 文件夹选择与权限持久化（§3.1 / §3.4）
↓
增量扫描 + Metadata（含 .lrc 边车文件）
↓
Drift
↓
歌曲列表
↓
搜索
```

## Phase 3 — 音乐管理

```text
收藏
最近播放
播放队列
我的歌单
```

## Phase 4 — 播放器 UI

```text
Mini Player
↓
Full Player
↓
Vinyl
↓
Tonearm
↓
Animation
```

## Phase 5 — 歌词

```text
LRC Parser
↓
自动歌词搜索
↓
搜索结果选择
↓
歌词缓存
↓
歌词同步滚动
```

## Phase 6 — 高级功能

```text
Waveform
音乐库统计
性能优化
异常处理
主题优化
测试补全与手动验收（§44）
恢复上次会话（可选，§43）
```

---

# 39. Claude Code 工作规则

开发过程中：

1. 不要随意改变已经确定的技术栈。
2. 不要为了实现简单功能增加大型依赖。
3. 修改功能前先检查现有架构。
4. 不要重复创建 AudioPlayer。
5. 不要让 UI Widget 直接管理核心业务逻辑。
6. 不要让 UI Widget 直接操作数据库。
7. 不要让 UI Widget 直接扫描文件系统。
8. 不要因为增加一个功能而重写整个项目。
9. 保持现有 API 和数据模型兼容。
10. 修改数据库结构时必须考虑 Migration。
11. 修改 AudioHandler 时必须检查后台播放是否仍然正常。
12. 修改播放器状态时必须检查 Mini Player、Player Screen、通知栏和锁屏状态。
13. 修改歌词逻辑时不能影响正常播放。
14. 修改主题时必须保证所有主要页面都能正确响应主题变化。
15. 优先进行小范围、可验证的修改。
16. 修改文件访问逻辑时必须检查 SAF 权限持久化与 Android 11+ 作用域存储行为（§3.4）。
17. 增加任何网络请求前先确认是否违反"只允许歌词搜索联网"原则（§2.1 / §13）。

---

# 40. 最重要的项目原则

这是一个：

**Local-first Music Player**

而不是：

**Online Music App**

核心架构应该始终保持：

```text
用户选择文件夹
        ↓
本地音乐库
        ↓
Drift
        ↓
Riverpod
        ↓
Flutter UI

                    ┌→ just_audio
                    │
Riverpod → AudioHandler
                    │
                    └→ audio_service
```

播放器的核心功能不能依赖网络。

网络只用于：

```text
歌词搜索
```

即使完全没有网络：

```text
导入音乐
播放音乐
收藏
最近播放
播放队列
我的歌单
搜索
黑胶唱片动画
歌词显示已有缓存
主题
音乐库统计
```

仍然必须正常工作。

---

# 41. 平台支持与权限

- 支持范围：Android 8.0+（minSdk 26），targetSdk 34（跟随最新稳定版）；
- 权限清单与"不申请"列表见 §3.3；
- 所有文件访问基于 SAF（§3.1），不申请 `MANAGE_EXTERNAL_STORAGE`；
- 媒体通知 / 锁屏 / 蓝牙控制基于 `audio_service` + MediaSession（§20 / §21）。

---

# 42. 首次启动与空状态

- 首次启动：没有任何音乐文件夹时，首页与音乐库显示引导卡片「添加音乐文件夹」，提供一键入口（§3.1）；
- 空状态必须覆盖：全部歌曲为空、收藏为空、最近播放为空、歌单为空、搜索无结果、文件夹列表为空；
- 所有空状态都要给出可执行的操作入口，而不是空白页。

---

# 43. 会话与状态恢复

- 播放队列、播放模式（循环 / 随机）属于**会话级状态**：默认 App 重启后清空（§9）；
- 可选增强「恢复上次会话」：保存并恢复 当前歌曲 id / 播放位置 / 播放模式 / 队列来源，作为设置项（默认关闭）；
- 收藏、歌单、文件夹、搜索历史等属于持久数据，必须落库（§26）。

---

# 44. 测试策略

- 单元测试：LRC Parser、队列管理（QueueManager）、统计聚合、排序 / 过滤；
- Widget 测试：Mini Player、播放页（唱片 / 歌词切换）、歌单增删、主题切换；
- 集成测试（真机）：SAF 目录选择 → 扫描 → 入库 → 播放全链路；
- 手动验收清单：后台播放 / 通知栏控制 / 锁屏 / 蓝牙耳机按键；断网时歌词失败不影响播放；权限撤销后的提示与恢复；
- 关键回归项：修改 AudioHandler 后检查 Mini Player / 播放页 / 通知栏 / 锁屏四端一致（§39-12）。

---

# 45. 明确的非目标（Out of Scope）

首版不做（除非另行确认）：

- 在线音乐播放 / 在线曲库 / 云端同步 / 账号系统 / 在线推荐（§2.1）
- 均衡器、音效增强、变速播放
- 多语言 i18n（首版 UI 文案为简体中文）
- 播客 / 有声书 / 视频
- 车机模式 / 手表端
- 歌词翻译 / 逐字歌词（Enhanced LRC）

---

# 46. 数据量目标与性能基准

- 目标：支撑 **1 万+ 首歌曲**的曲库流畅运行；
- 列表滚动：长列表虚拟化 + 封面懒加载（禁止一次性解码全部 Artwork）；
- 数据库索引：`title / artist / album / fileName` 建立索引，搜索走索引（§29）；
- 统计聚合：从数据库聚合（§31），不逐文件读取；
- 播放进度：只有 ProgressBar / Lyrics / CurrentTime 订阅 position（§33），首页与列表页不得因进度变化 rebuild。