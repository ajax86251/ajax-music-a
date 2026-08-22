import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../audio/audio_state.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../features/library/library_controller.dart';
import '../../features/lyrics/lyrics_view.dart';
import '../playlists/playlist_picker.dart';
import '../../widgets/common/app_back_button.dart';
import '../../widgets/vinyl_player/vinyl_player.dart';

/// 沉浸式播放页（claude.md §15 / §16 / §18 / §36）
/// - 黑胶唱片 + 唱臂动画（Phase 4）
/// - 点击唱片区域 ⇄ 歌词模式（Phase 5 接入真实滚动歌词）
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  bool _lyricsMode = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ps = ref.watch(playerControllerProvider);
    final ctrl = ref.read(playerControllerProvider.notifier);
    final item = ps.current;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(icon: Icons.keyboard_arrow_down),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.music_off_outlined,
                size: 56,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 14),
              Text('暂无播放内容', style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 8),
              Text(
                '去「音乐库」选择一首歌吧',
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    final colors = AppColors.coverGradientFor(
      item.album.isEmpty ? item.title : item.album,
    );

    return Scaffold(
      body: Stack(
        children: [
          // 沉浸背景：封面渐变模糊（claude.md §16）
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: colors,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor
                  .withValues(alpha: 0.78),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // 顶栏
                Row(
                  children: [
                    const AppBackButton(
                      icon: Icons.keyboard_arrow_down,
                      tooltip: '最小化',
                    ),
                    const Expanded(
                      child: Text(
                        '正在播放',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_horiz),
                      onPressed: () => _toast(context, '更多操作'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 舞台：黑胶 / 歌词 双模式（claude.md §18）
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _lyricsMode = !_lyricsMode),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 420),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.92, end: 1.0).animate(anim),
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                      ),
                      child: _lyricsMode
                          ? LyricsView(
                              key: ValueKey('lyrics-${item.id}'),
                              songId: int.tryParse(item.id) ?? -1,
                            )
                          : Center(
                              key: const ValueKey('vinyl'),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // 唱片氛围光晕（取自专辑主色）
                                  Container(
                                    width: 360,
                                    height: 360,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          colors.first.withValues(alpha: 0.34),
                                          colors.last.withValues(alpha: 0.10),
                                          Colors.transparent,
                                        ],
                                        stops: const [0, 0.5, 1],
                                      ),
                                    ),
                                  ),
                                  VinylPlayer(
                                    albumName: item.album.isEmpty
                                        ? item.title
                                        : item.album,
                                    artworkPath: item.artworkPath,
                                    playing: ps.playing,
                                    size: 280,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),

                // 歌曲信息
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item.artist} · ${item.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 进度条（仅本页订阅 position，claude.md §33）
                _ProgressSection(item: item, controller: ctrl),
                const SizedBox(height: 6),

                // 主控制
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 26,
                      color: ps.shuffle
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      icon: const Icon(Icons.shuffle),
                      onPressed: () async {
                        await ctrl.toggleShuffle();
                        if (!context.mounted) return;
                        _toast(
                          context,
                          ref.read(playerControllerProvider).shuffle
                              ? '已开启随机播放'
                              : '已关闭随机播放',
                        );
                      },
                    ),
                    const SizedBox(width: 18),
                    IconButton(
                      iconSize: 40,
                      icon: const Icon(Icons.skip_previous),
                      onPressed: ctrl.previous,
                    ),
                    const SizedBox(width: 12),
                    _PlayButton(
                      playing: ps.playing,
                      onPressed: ctrl.togglePlay,
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      iconSize: 40,
                      icon: const Icon(Icons.skip_next),
                      onPressed: ctrl.next,
                    ),
                    const SizedBox(width: 18),
                    IconButton(
                      iconSize: 26,
                      color: ps.repeat != PlaybackRepeat.off
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      icon: Icon(
                        ps.repeat == PlaybackRepeat.one
                            ? Icons.repeat_one
                            : Icons.repeat,
                      ),
                      onPressed: () {
                        ctrl.cycleRepeat();
                        final mode = ref.read(playerControllerProvider).repeat;
                        _toast(context, switch (mode) {
                          PlaybackRepeat.one => '已开启单曲循环',
                          PlaybackRepeat.all => '已开启列表循环',
                          PlaybackRepeat.off => '已关闭循环播放',
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 副控制
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _FavoriteButton(currentId: item.id),
                    IconButton(
                      icon: const Icon(Icons.queue_music),
                      onPressed: () => context.push('/queue'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.lyrics_outlined),
                      onPressed: () => context.push('/lyrics-search'),
                    ),
                    IconButton(
                      tooltip: '加入歌单',
                      icon: const Icon(Icons.playlist_add),
                      onPressed: () {
                        final songId = int.tryParse(item.id);
                        if (songId == null || songId <= 0) {
                          _toast(context, '仅音乐库歌曲可加入歌单');
                          return;
                        }
                        showPlaylistPicker(
                          context,
                          ref,
                          songId: songId,
                          title: item.title,
                          artist: item.artist,
                          album: item.album,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
      );
  }
}

/// 收藏（读取库中真实状态）
class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.currentId});

  final String currentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favs = ref.watch(favoritesProvider).value ?? const [];
    final songId = int.tryParse(currentId);
    final fav = songId != null && favs.any((s) => s.id == songId);

    return IconButton(
      icon: Icon(
        fav ? Icons.favorite : Icons.favorite_border,
        color: fav ? Colors.redAccent : null,
      ),
      onPressed: songId == null
          ? null
          : () async {
              await ref.read(libraryActionsProvider).setFavorite(songId, !fav);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(fav ? '已取消喜欢' : '已收藏'),
                    duration: const Duration(seconds: 1),
                  ),
                );
            },
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.onPressed});

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 72,
          height: 72,
          child: Icon(
            playing ? Icons.pause : Icons.play_arrow,
            size: 36,
            color: scheme.onPrimary,
          ),
        ),
      ),
    );
  }
}

/// 进度条：订阅 positionStream，拖动结束时 seek
class _ProgressSection extends ConsumerStatefulWidget {
  const _ProgressSection({required this.item, required this.controller});

  final PlayableItem item;
  final PlayerController controller;

  @override
  ConsumerState<_ProgressSection> createState() => _ProgressSectionState();
}

class _ProgressSectionState extends ConsumerState<_ProgressSection> {
  double _dragValue = -1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final handler = ref.watch(audioHandlerProvider);
    return StreamBuilder<Duration>(
      stream: handler.positionStream,
      builder: (context, snap) {
        final pos = _dragValue >= 0
            ? Duration(milliseconds: _dragValue.round())
            : (snap.data ?? Duration.zero);
        final total = widget.item.duration.inMilliseconds > 0
            ? widget.item.duration.inMilliseconds.toDouble()
            : 1.0;
        final value = pos.inMilliseconds.clamp(0, total.toInt()).toDouble();

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Slider(
                value: value,
                max: total,
                onChangeStart: (_) => setState(() => _dragValue = value),
                onChanged: (v) => setState(() => _dragValue = v),
                onChangeEnd: (v) {
                  setState(() => _dragValue = -1);
                  widget.controller.seek(Duration(milliseconds: v.round()));
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      Formatters.duration(pos),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      Formatters.duration(widget.item.duration),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
