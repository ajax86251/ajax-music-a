import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../library/library_controller.dart';

/// 展示「加入歌单」底部弹层（歌曲列表行与播放页共用）。
///
/// 支持把当前歌曲加入已有歌单，或直接新建歌单并加入。
Future<void> showPlaylistPicker(
  BuildContext context,
  WidgetRef ref, {
  required int songId,
  required String title,
  required String artist,
  required String album,
}) async {
  final playlists = ref.read(playlistsProvider).value ?? const [];
  final actions = ref.read(libraryActionsProvider);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.music_note),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                if (artist.isNotEmpty) artist,
                if (album.isNotEmpty) album,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(height: 1),
          const ListTile(
            title: Text(
              '加入歌单',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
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
                  await actions.addSongToPlaylist(p.playlist.id, songId);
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
              _promptCreatePlaylist(context, ref, songId: songId);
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
  WidgetRef ref, {
  required int songId,
}) async {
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
  await actions.addSongToPlaylist(pl.id, songId);
  if (context.mounted) _toast(context, '歌单「$name」已创建，歌曲已加入');
}

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
}
