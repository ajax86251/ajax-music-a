import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 我喜欢的音乐（claude.md §7：收藏状态持久化到本地数据库）
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final favs = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('我喜欢的音乐'),
        leading: const AppBackButton(),
      ),
      body: favs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (songs) {
          if (songs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.favorite_border,
                    size: 56,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '还没有喜欢的歌曲',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '播放时点击歌曲右侧的 ♥ 收藏到这里',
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
