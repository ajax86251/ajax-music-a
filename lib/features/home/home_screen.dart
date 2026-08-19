import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/album_art.dart';
import '../library/library_controller.dart';

/// 首页（claude.md §5 / §12 / §37）
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _quickEntries = [
    (
      icon: Icons.music_note,
      color: Color(0xFF4568DC),
      label: '全部歌曲',
      route: '/library',
    ),
    (
      icon: Icons.favorite,
      color: Color(0xFFFF4D6D),
      label: '我喜欢',
      route: '/favorites',
    ),
    (
      icon: Icons.history,
      color: Color(0xFFF2994A),
      label: '最近播放',
      route: '/recent',
    ),
    (
      icon: Icons.queue_music,
      color: Color(0xFF11998E),
      label: '我的歌单',
      route: '/playlists',
    ),
    (
      icon: Icons.playlist_play,
      color: Color(0xFF8E2DE2),
      label: '播放队列',
      route: '/queue',
    ),
    (
      icon: Icons.folder_outlined,
      color: Color(0xFF00C6FF),
      label: '音乐文件夹',
      route: '/folders',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final stats = ref.watch(libraryStatsProvider).value;
    final recent = ref.watch(recentProvider).value ?? const <Song>[];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.brandGradientTop,
                        AppColors.brandGradientBottom,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.music_note,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ajax Music',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '本地音乐播放器 · 离线优先',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _StatsHeroCard(stats: stats, onTap: () => context.push('/stats')),
          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '快捷入口',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
              children: _quickEntries
                  .map(
                    (e) => _QuickItem(
                      e: e,
                      recentSong: e.route == '/recent' && recent.isNotEmpty
                          ? recent.first
                          : null,
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 24),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '最近播放',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                InkWell(
                  onTap: () => context.push('/recent'),
                  child: Row(
                    children: [
                      Text(
                        '更多',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 26),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.history,
                      size: 40,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '还没有播放记录\n去「音乐库」听一首吧',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 176,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: recent.length,
                itemBuilder: (context, i) {
                  final song = recent[i];
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playQueue(
                              recent.map(playableFromSong).toList(),
                              startIndex: i,
                            );
                        context.push('/player');
                      },
                      child: SizedBox(
                        width: 112,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AlbumArt(
                              seed: song.album.isEmpty
                                  ? song.title
                                  : song.album,
                              artworkPath: song.artworkPath,
                              size: 112,
                              borderRadius: 12,
                              fontSize: 38,
                            ),
                            const SizedBox(height: 6),
                            // 文本区用 Expanded + ClipRect 兜底，避免字体缩放时 RenderFlex overflow
                            Expanded(
                              child: ClipRect(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title.isEmpty
                                            ? song.fileName
                                            : song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '我的歌单',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                InkWell(
                  onTap: () => context.push('/playlists'),
                  child: Row(
                    children: [
                      Text(
                        '更多',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _PlaylistsStrip(),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// 首页「我的歌单」横向卡片
class _PlaylistsStrip extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    if (playlists.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 26),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(
                Icons.queue_music,
                size: 40,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 10),
              Text(
                '还没有歌单\n点击右上角「更多」去创建',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SizedBox(
      height: 176,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: playlists.length,
        itemBuilder: (context, i) {
          final p = playlists[i];
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/playlist/${p.playlist.id}'),
              child: SizedBox(
                width: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AlbumArt(
                      seed: p.playlist.name,
                      size: 112,
                      borderRadius: 12,
                      fontSize: 38,
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.playlist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${p.songCount} 首',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatsHeroCard extends StatelessWidget {
  const _StatsHeroCard({required this.stats, required this.onTap});

  final LibraryStats? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : scheme.onPrimaryContainer;
    final fgDim = isDark
        ? Colors.white.withValues(alpha: 0.55)
        : scheme.onPrimaryContainer.withValues(alpha: 0.65);
    final counts = s == null
        ? '加载中…'
        : '${s.songCount} 首歌曲 · ${s.albumCount} 张专辑 · ${s.artistCount} 位歌手';
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      color: isDark ? const Color(0xFF1C2334) : scheme.primaryContainer,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: -8,
              bottom: -30,
              child: Text(
                '♪',
                style: TextStyle(
                  fontSize: 130,
                  color: fg.withValues(alpha: isDark ? 0.12 : 0.08),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bar_chart, size: 15, color: fgDim),
                      const SizedBox(width: 5),
                      Text(
                        '音乐库统计',
                        style: TextStyle(fontSize: 12.5, color: fgDim),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    counts,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.storage, size: 15, color: fgDim),
                      const SizedBox(width: 4),
                      Text(
                        s == null
                            ? '…'
                            : '${Formatters.totalDuration(s.totalDuration)} · ${Formatters.bytes(s.totalSize)} · ${s.folderCount} 个文件夹',
                        style: TextStyle(fontSize: 12.5, color: fgDim),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({required this.e, this.recentSong});

  final ({IconData icon, Color color, String label, String route}) e;
  final Song? recentSong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final song = recentSong;
    final artworkPath = song?.artworkPath;
    final hasRecentArtwork = artworkPath != null && artworkPath.isNotEmpty;

    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (e.route == '/library') {
            context.go(e.route);
          } else {
            context.push(e.route);
          }
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (hasRecentArtwork)
              AlbumArt(
                seed: song!.album.isEmpty ? song.title : song.album,
                artworkPath: artworkPath,
                size: 44,
                borderRadius: 14,
              )
            else
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: e.color,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(e.icon, color: Colors.white, size: 22),
              ),
            const SizedBox(height: 8),
            Text(
              e.label,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
