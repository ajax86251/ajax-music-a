import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 歌手详情（claude.md §6：热门歌曲 / 播放全部）
class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({super.key, required this.artistName});

  final String artistName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final songsAsync = ref.watch(songsByArtistProvider(artistName));

    return Scaffold(
      appBar: AppBar(title: const Text('歌手'), leading: const AppBackButton()),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (songs) {
          if (songs.isEmpty) {
            return const Center(child: Text('暂无歌曲'));
          }
          final albums = songs.map((s) => s.album).toSet().length;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: scheme.primary.withValues(alpha: 0.15),
                      foregroundColor: scheme.primary,
                      child: Text(
                        Formatters.firstChar(artistName),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      artistName,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${songs.length} 首歌曲 · $albums 张专辑',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playQueue(songs.map(playableFromSong).toList());
                        context.push('/player');
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('播放全部'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ...songs.map(
                (song) => SongTile(
                  song: song,
                  showAlbum: true,
                  onTap: () {
                    ref
                        .read(playerControllerProvider.notifier)
                        .playQueue(
                          songs.map(playableFromSong).toList(),
                          startIndex: songs.indexOf(song),
                        );
                    context.push('/player');
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
