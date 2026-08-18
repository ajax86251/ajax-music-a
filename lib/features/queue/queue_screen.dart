import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/audio_controller.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/common/album_art.dart';

/// 播放队列（claude.md §9：当前播放 / 移除 / 清空；拖动排序 Phase 3）
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final ps = ref.watch(playerControllerProvider);
    final ctrl = ref.read(playerControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('播放队列'),
        leading: const AppBackButton(),
        actions: [
          if (ps.queue.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClear(context, ctrl),
            ),
        ],
      ),
      body: ps.queue.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.queue_music,
                    size: 56,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '队列为空',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '从任意列表点歌即可加入队列',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: ps.queue.length,
              itemBuilder: (context, i) {
                final item = ps.queue[i];
                final isCurrent = i == ps.index;
                return ListTile(
                  leading: AlbumArt(
                    seed: item.album,
                    artworkPath: item.artworkPath,
                    size: 44,
                    borderRadius: 10,
                  ),
                  title: Row(
                    children: [
                      if (isCurrent)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.graphic_eq,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ),
                      Flexible(
                        child: Text(
                          item.title,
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
                  subtitle: Text(
                    item.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isCurrent)
                        IconButton(
                          icon: const Icon(Icons.play_arrow),
                          onPressed: () => ctrl.playAt(i),
                        ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => ctrl.removeAt(i),
                      ),
                    ],
                  ),
                  onTap: isCurrent ? null : () => ctrl.playAt(i),
                );
              },
            ),
    );
  }

  void _confirmClear(BuildContext context, PlayerController ctrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空播放队列'),
        content: const Text('将清空队列中的所有歌曲。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ctrl.clearQueue();
            },
            child: const Text('清空'),
          ),
        ],
      ),
    );
  }
}
