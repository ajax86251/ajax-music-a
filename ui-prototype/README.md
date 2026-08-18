# Ajax Music · Web UI 原型

基于 `CLAUDE.md`（Flutter 本地音乐播放器需求）设计的**网页版 UI 原型**。
纯静态 HTML/CSS/JS，**零依赖、零网络请求**，用于在开发前确认页面结构、交互流程与视觉风格。

## 如何预览

```bash
# 任意静态文件服务器，例如：
python -m http.server 4173
# 或
npx serve .
```

然后浏览器打开：`http://127.0.0.1:4173/ui-prototype/`

> 桌面浏览器会显示为手机宽度的画框；直接手机浏览器打开即为全屏效果。

## 页面地图（路由）

| 路由 | 页面 | 对应 Flutter 功能 |
|---|---|---|
| `#/home` | 首页（统计卡片 + 快捷入口 + 最近播放 + 我的歌单） | features/home |
| `#/library` | 音乐库（歌曲 / 专辑 / 歌手 / 歌单 四 Tab） | features/library |
| `#/songs` | 全部歌曲（播放 / 收藏 / 排序 / 更多菜单） | features/songs |
| `#/albums` · `#/album/:name` | 专辑列表 / 专辑详情 | features/albums |
| `#/artists` · `#/artist/:name` | 歌手列表 / 歌手详情 | features/artists |
| `#/playlists` · `#/playlist/:id` | 我的歌单 / 歌单详情（新建/重命名/删除/增删歌曲） | features/playlists |
| `#/favorites` | 我喜欢的音乐（收藏持久化） | features/favorites |
| `#/recent` | 最近播放（真实播放后记录） | features/recent |
| `#/queue` | 播放队列（当前播放 / 移除 / 清空） | features/queue |
| `#/search` | 全局搜索（基于本地索引，实时过滤） | features/search |
| `#/player` | 沉浸式播放页（黑胶唱片 + 唱臂 + 歌词双模式） | features/player + widgets/vinyl_player |
| `#/lyrics-search` | 歌词搜索与手动选择（联网仅此功能） | features/lyrics |
| `#/folders` | 已添加文件夹（仅扫描用户选择目录） | features/folders |
| `#/stats` | 音乐库统计 | features/settings |
| `#/settings` | 设置（主题 / 播放 / 歌词 / 音乐库 / 关于） | features/settings + app/theme |

底部 Tab：**首页 / 音乐库 / 搜索 / 设置**；非播放页底部常驻 **Mini Player**（点击进入全屏播放页）。

## 原型已模拟的交互

- 点歌即播：歌曲列表、专辑、歌手、歌单、搜索、最近播放均可作为播放队列来源
- 黑胶唱片旋转动画 + 唱臂抬起/落下（CSS animation，播放/暂停切换）
- 点击唱片区域 ⇄ 歌词模式（Fade/Scale 过渡），歌词随模拟进度高亮滚动
- 播放控制：上一首 / 播放暂停 / 下一首 / 随机 / 单曲循环 / 列表循环 / 顺序播放 / 拖拽进度
- 歌曲“更多”菜单：立即播放 / 下一首播放 / 加入歌单 / 收藏 / 查看专辑 / 查看歌手 / 从歌单移除 / 从音乐库移除
- 收藏、歌单、文件夹、主题、搜索历史等状态持久化到 `localStorage`
- “从音乐库移除”/“删除歌单”/“移除文件夹”均带二次确认，且**明确不删除设备文件**

## 视觉规范（可直接迁移到 Flutter ThemeData）

- 三套主题：`深色`（默认）、`暗色/AMOLED`（纯黑）、`浅色`，由 CSS 变量统一管理（对应 AppTheme Light/Dark/Darker）
- 主色 `#2FD77E`（渐变绿，参考酷狗），强调色红 `#FF4D6D`（收藏）
- 专辑封面：**渐变色 + 首字**占位（无网络图片），正式版替换为 embedded artwork
- 圆角 10–20px、弱边框、弱阴影，避免高密度信息与过度卡片化

## 开发对照建议（与 CLAUDE.md 第 38 节 Phase 对应）

1. Phase 1–2：按 `#/home`、`#/library`、`#/songs`、`#/folders` 的结构搭 Flutter 页面骨架 + 主题
2. Phase 3：`#/favorites`、`#/recent`、`#/queue`、`#/playlists` 交互逻辑（Riverpod + Drift）
3. Phase 4：`#/player` 的 Mini Player → 全屏播放页 → Vinyl/Tonearm 动画
4. Phase 5：`#/lyrics-search` 与播放页歌词滚动（自研 LRC Parser）
5. Phase 6：`#/stats` 统计与性能优化

## 文件结构

```text
ui-prototype/
├── index.html      # 应用壳（view / miniplayer / tabbar / sheet / toast）
├── css/style.css   # 主题变量 + 全部样式
├── js/
│   ├── data.js     # 模拟音乐库数据（歌曲/专辑/歌手/歌单/文件夹）
│   ├── ui.js       # 图标库 / 封面生成 / 弹层 / Toast
│   ├── pages.js    # 页面模板渲染
│   └── app.js      # 路由 / 状态 / 事件委托 / 模拟播放器
└── README.md
```
