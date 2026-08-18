import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../features/settings/settings_controller.dart';
import 'lyrics_controller.dart';

/// 滚动歌词视图（claude.md §14：根据 Audio Position 实时高亮 + 自动滚动）
/// 仅本视图订阅 positionStream（claude.md §33）。
class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({super.key, required this.songId});

  final int songId;

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  static const double _lineHeight = 48;
  final ScrollController _scroll = ScrollController();
  int _lastActive = -1;
  bool _autoFetching = false;
  int? _autoFetchedFor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollTo(int index) {
    if (index < 0 || !_scroll.hasClients) return;
    final target =
        (index * _lineHeight) -
        (_scroll.position.viewportDimension / 2) +
        (_lineHeight / 2);
    _scroll.animateTo(
      target.clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _autoFetch() async {
    final item = ref.read(playerControllerProvider).current;
    final songId = int.tryParse(item?.id ?? '');
    if (item == null || songId == null) {
      setState(() => _autoFetching = false);
      return;
    }
    await ref
        .read(lyricsActionsProvider)
        .autoFetchAndCache(
          songId: songId,
          title: item.title,
          artist: item.artist,
          album: item.album,
          durationSeconds: item.duration.inSeconds,
        );
    if (!mounted) return;
    setState(() => _autoFetching = false);
    // ok=true 时 lyricsProvider 已被 invalidate，自动重建显示歌词
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final doc = ref.watch(lyricsProvider(widget.songId));

    return doc.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyLyrics(onSearch: _goSearch),
      data: (d) {
        if (d == null || d.isEmpty) {
          // 自动搜索（设置中可关闭）：仅在未尝试过时触发一次
          final autoLyric = ref.watch(settingsControllerProvider).autoLyric;
          if (autoLyric && _autoFetchedFor != widget.songId && !_autoFetching) {
            _autoFetchedFor = widget.songId;
            _autoFetching = true;
            WidgetsBinding.instance.addPostFrameCallback((_) => _autoFetch());
          }
          if (_autoFetching) {
            return const Center(child: CircularProgressIndicator());
          }
          return _EmptyLyrics(onSearch: _goSearch);
        }

        // 纯文本歌词（无时间轴）：静态展示，不逐句高亮/滚动
        if (!d.synced) {
          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 24,
                  ),
                  itemCount: d.lines.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      d.lines[i].text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  '纯文本歌词（无时间轴），无法逐句同步',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          );
        }

        final handler = ref.watch(audioHandlerProvider);
        return StreamBuilder<Duration>(
          stream: handler.positionStream,
          builder: (context, snap) {
            final active = d.indexAt(snap.data ?? Duration.zero);
            if (active != _lastActive) {
              _lastActive = active;
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _scrollTo(active),
              );
            }
            return ListView.builder(
              controller: _scroll,
              itemExtent: _lineHeight,
              padding: EdgeInsets.symmetric(
                vertical: MediaQuery.of(context).size.height * 0.36,
              ),
              itemCount: d.lines.length,
              itemBuilder: (context, i) {
                final isActive = i == active;
                return AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(
                    fontSize: isActive ? 17.5 : 15,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                    color: isActive ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  child: Text(
                    d.lines[i].text.isEmpty ? '…' : d.lines[i].text,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _goSearch() => context.push('/lyrics-search');
}

class _EmptyLyrics extends StatelessWidget {
  const _EmptyLyrics({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lyrics_outlined,
            size: 44,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            '暂无歌词',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击下方按钮搜索，或检查音频同目录\n是否有同名 .lrc 文件',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: scheme.onSurfaceVariant,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onSearch,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('搜索歌词'),
          ),
        ],
      ),
    );
  }
}
