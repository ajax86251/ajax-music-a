import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 最近播放（claude.md §8 / §30：真实播放后记录，按 playedAt 倒序）
class RecentScreen extends ConsumerWidget {
  const RecentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final recent = ref.watch(recentProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('最近播放'), leading: const AppBackButton()),
      body: recent.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (songs) {
          if (songs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.history,
                    size: 56,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '暂无播放记录',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '真实播放过的歌曲才会出现在这里',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: songs.length,
            itemBuilder: (context, i) {
              final song = songs[i];
              return SongTile(
                song: song,
                onTap: () {
                  ref
                      .read(playerControllerProvider.notifier)
                      .playQueue(
                        songs.map(playableFromSong).toList(),
                        startIndex: i,
                      );
                  context.push('/player');
                },
              );
            },
          );
        },
      ),
    );
  }
}
