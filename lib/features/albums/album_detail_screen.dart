import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../core/utils/formatters.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/album_art.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 专辑详情（claude.md §6：播放全部 / 歌曲列表）
class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({super.key, required this.albumName});

  final String albumName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final songsAsync = ref.watch(songsByAlbumProvider(albumName));

    return Scaffold(
      appBar: AppBar(title: const Text('专辑'), leading: const AppBackButton()),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (songs) {
          if (songs.isEmpty) {
            return const Center(child: Text('专辑为空'));
          }
          final artist = songs.first.artist;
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
                      seed: albumName,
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
                            albumName,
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
                            '$artist · ${songs.length} 首 · ${Formatters.totalDuration(total)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              FilledButton.icon(
                                onPressed: () => _playAll(context, ref, songs),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('播放全部'),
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
              ...songs.map(
                (song) => SongTile(
                  song: song,
                  showAlbum: false,
                  onTap: () => _play(context, ref, songs, songs.indexOf(song)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _playAll(BuildContext context, WidgetRef ref, List<Song> songs) {
    ref
        .read(playerControllerProvider.notifier)
        .playQueue(songs.map(playableFromSong).toList());
    context.push('/player');
  }

  void _play(BuildContext context, WidgetRef ref, List<Song> songs, int index) {
    ref
        .read(playerControllerProvider.notifier)
        .playQueue(songs.map(playableFromSong).toList(), startIndex: index);
    context.push('/player');
  }
}
