import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../core/utils/formatters.dart';
import '../../data/data_providers.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/album_art.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 歌单详情（claude.md §10：播放 / 随机 / 重命名 / 删除 / 增删歌曲 / 加入播放队列）
class PlaylistDetailScreen extends ConsumerWidget {
  const PlaylistDetailScreen({super.key, required this.playlistId});

  final int playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final playlistsAsync = ref.watch(playlistsProvider);
    final songsAsync = ref.watch(playlistSongsProvider(playlistId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('歌单'),
        leading: const AppBackButton(),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_horiz),
            onPressed: () => _showMore(context, ref),
          ),
        ],
      ),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (songs) {
          final pl = playlistsAsync.value
              ?.where((p) => p.playlist.id == playlistId)
              .firstOrNull;
          final name = pl?.playlist.name ?? '歌单';
          final total = songs.fold<Duration>(
            Duration.zero,
            (a, s) => a + Duration(milliseconds: s.durationMs),
          );

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AlbumArt(
                      seed: name,
                      size: 118,
                      borderRadius: 16,
                      fontSize: 44,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${songs.length} 首 · ${Formatters.totalDuration(total)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              FilledButton.icon(
                                onPressed: () => _play(context, ref, songs),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('播放全部'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _play(context, ref, songs, shuffle: true),
                                icon: const Icon(Icons.shuffle, size: 18),
                                label: const Text('随机播放'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              if (songs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(
                        Icons.music_off_outlined,
                        size: 48,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '歌单还是空的\n从歌曲「更多」菜单加入歌单',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...songs.map(
                  (song) => SongTile(
                    song: song,
                    showAlbum: false,
                    onTap: () => _play(
                      context,
                      ref,
                      songs,
                      startIndex: songs.indexOf(song),
                    ),
                    trailing: IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 20,
                      icon: const Icon(Icons.close),
                      tooltip: '从歌单移除',
                      onPressed: () => ref
                          .read(libraryActionsProvider)
                          .removeSongFromPlaylist(playlistId, song.id),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _play(
    BuildContext context,
    WidgetRef ref,
    List<Song> songs, {
    bool shuffle = false,
    int startIndex = 0,
  }) {
    final controller = ref.read(playerControllerProvider.notifier);
    final items = songs.map(playableFromSong).toList();
    if (shuffle) {
      items.shuffle(Random());
      controller.playQueue(items);
    } else {
      controller.playQueue(items, startIndex: startIndex);
    }
    context.push('/player');
  }

  void _showMore(BuildContext context, WidgetRef ref) {
    final actions = ref.read(libraryActionsProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.queue_music),
              title: const Text('加入播放队列'),
              onTap: () async {
                Navigator.pop(ctx);
                final songs = await ref
                    .read(libraryRepositoryProvider)
                    .playlistSongs(playlistId);
                await controller.enqueue(songs.map(playableFromSong).toList());
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('已加入播放队列'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('重命名歌单'),
              onTap: () {
                Navigator.pop(ctx);
                _promptRename(context, ref, actions);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                '删除歌单',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context, ref, actions);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _promptRename(
    BuildContext context,
    WidgetRef ref,
    LibraryActions actions,
  ) async {
    final playlists = await ref.read(libraryRepositoryProvider).playlists();
    if (!context.mounted) return;
    final current =
        playlists
            .where((p) => p.playlist.id == playlistId)
            .firstOrNull
            ?.playlist
            .name ??
        '';
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名歌单'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await actions.renamePlaylist(playlistId, name);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('歌单已重命名'), duration: Duration(seconds: 1)),
      );
    }
  }

  void _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    LibraryActions actions,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除歌单'),
        content: const Text('仅删除歌单本身，不会删除任何音乐文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await actions.deletePlaylist(playlistId);
              if (!context.mounted) return;
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/playlists');
              }
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
