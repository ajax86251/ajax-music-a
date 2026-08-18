import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/audio_controller.dart';
import '../../core/utils/formatters.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../features/library/library_controller.dart';
import 'common/album_art.dart';

/// 歌曲列表行（全部歌曲 / 专辑 / 歌手 / 搜索 / 收藏 / 歌单共用）
class SongTile extends ConsumerWidget {
  const SongTile({
    super.key,
    required this.song,
    this.showAlbum = true,
    this.onTap,
    this.trailing,
  });

  final Song song;
  final bool showAlbum;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final current = ref.watch(playerControllerProvider).current;
    final isCurrent = current?.uri == song.uri;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            AlbumArt(
              seed: song.album.isEmpty ? song.title : song.album,
              artworkPath: song.artworkPath,
              size: 44,
              borderRadius: 10,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isCurrent)
                        Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: Icon(
                            Icons.graphic_eq,
                            size: 15,
                            color: scheme.primary,
                          ),
                        ),
                      Flexible(
                        child: Text(
                          song.title.isEmpty ? song.fileName : song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: isCurrent
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isCurrent
                                ? scheme.primary
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    showAlbum ? '${song.artist} · ${song.album}' : song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              Formatters.duration(Duration(milliseconds: song.durationMs)),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            trailing ??
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FavoriteButton(song: song),
                    _MoreButton(song: song),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav = song.isFavorite;
    return IconButton(
      visualDensity: VisualDensity.compact,
      iconSize: 20,
      icon: Icon(
        fav ? Icons.favorite : Icons.favorite_border,
        color: fav ? Colors.redAccent : null,
      ),
      onPressed: () async {
        await ref.read(libraryActionsProvider).setFavorite(song.id, !fav);
        if (!context.mounted) return;
        _toast(context, fav ? '已取消喜欢' : '已加入「我喜欢的音乐」');
      },
    );
  }
}

class _MoreButton extends ConsumerWidget {
  const _MoreButton({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      iconSize: 20,
      icon: const Icon(Icons.more_vert),
      onPressed: () => _showSongMenu(context, ref, song),
    );
  }
}

void _showSongMenu(BuildContext context, WidgetRef ref, Song song) {
  final controller = ref.read(playerControllerProvider.notifier);
  final actions = ref.read(libraryActionsProvider);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: AlbumArt(
              seed: song.album.isEmpty ? song.title : song.album,
              artworkPath: song.artworkPath,
              size: 40,
              borderRadius: 8,
            ),
            title: Text(
              song.title.isEmpty ? song.fileName : song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${song.artist} · ${song.album}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.play_arrow),
            title: const Text('立即播放'),
            onTap: () {
              Navigator.pop(ctx);
              controller.playQueue([playableFromSong(song)]);
            },
          ),
          ListTile(
            leading: const Icon(Icons.skip_next),
            title: const Text('下一首播放'),
            onTap: () {
              Navigator.pop(ctx);
              controller.playNext(playableFromSong(song));
              _toast(context, '已加入「下一首播放」');
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add),
            title: const Text('加入歌单'),
            onTap: () {
              Navigator.pop(ctx);
              _showPlaylistPicker(context, ref, song);
            },
          ),
          ListTile(
            leading: Icon(
              song.isFavorite ? Icons.favorite : Icons.favorite_border,
              color: song.isFavorite ? Colors.redAccent : null,
            ),
            title: Text(song.isFavorite ? '取消喜欢' : '喜欢'),
            onTap: () async {
              Navigator.pop(ctx);
              await actions.setFavorite(song.id, !song.isFavorite);
              if (!context.mounted) return;
              _toast(context, song.isFavorite ? '已取消喜欢' : '已收藏');
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

void _showPlaylistPicker(BuildContext context, WidgetRef ref, Song song) {
  final playlists = ref.read(playlistsProvider).value ?? const [];
  final actions = ref.read(libraryActionsProvider);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text('加入歌单', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          if (playlists.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('还没有歌单，先新建一个吧'),
            )
          else
            ...playlists.map(
              (p) => ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(
                  p.playlist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${p.songCount} 首'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await actions.addSongToPlaylist(p.playlist.id, song.id);
                  if (context.mounted) {
                    _toast(context, '已加入歌单「${p.playlist.name}」');
                  }
                },
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('新建歌单'),
            onTap: () {
              Navigator.pop(ctx);
              _promptCreatePlaylist(context, ref, song);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<void> _promptCreatePlaylist(
  BuildContext context,
  WidgetRef ref,
  Song song,
) async {
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('新建歌单'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 24,
        decoration: const InputDecoration(hintText: '歌单名称'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('创建'),
        ),
      ],
    ),
  );
  if (name == null || name.isEmpty) return;
  final actions = ref.read(libraryActionsProvider);
  final pl = await actions.createPlaylist(name);
  await actions.addSongToPlaylist(pl.id, song.id);
  if (context.mounted) _toast(context, '歌单「$name」已创建，歌曲已加入');
}

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
}
