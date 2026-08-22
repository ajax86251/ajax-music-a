import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../features/settings/settings_controller.dart';
import 'lrc_parser.dart';
import 'lyrics_controller.dart';
import 'lyrics_fallback.dart';

/// 滚动歌词视图（claude.md §14：根据 Audio Position 实时高亮 + 自动滚动）
/// 仅本视图订阅 positionStream（claude.md §33）。
///
/// 参考 Windows 版歌词逻辑：本地 .lrc / 内嵌 / 网络都没有真实歌词时，
/// 用「占位歌词」兜底，保证歌词面板始终有内容可滚动。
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
  List<LyricLine>? _renderedLines;
  bool _autoFetching = false;
  int? _autoFetchedFor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollTo(int index) {
    if (index < 0 || !_scroll.hasClients) return;
    // 与 ListView 的上下留白保持一致（36% 屏高），否则高亮行会停在中心下方
    final topPadding = MediaQuery.of(context).size.height * 0.36;
    final target =
        topPadding +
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
    if (item == null || songId == null || songId != widget.songId) {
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
    // ok=true 时 lyricsProvider 已被 invalidate，自动重建显示歌词；
    // 失败时下方展示占位歌词兜底
  }

  int _indexAt(List<LyricLine> lines, Duration position) {
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (position >= lines[i].timestamp) {
        idx = i;
      } else {
        break;
      }
    }
    return idx;
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(lyricsProvider(widget.songId));

    return doc.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _buildFallback(),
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
          // 自动搜索已尝试仍无歌词（或设置关闭自动搜索）→ 占位歌词兜底
          return _buildFallback();
        }
        return _buildTimed(
          lines: d.lines,
          hint: _sourceHint(d),
        );
      },
    );
  }

  String? _sourceHint(LrcDocument d) => switch (d.source) {
    'local' => '本地歌词',
    'tag' => '内嵌歌词',
    'manual' => '手动选择的歌词',
    _ => d.synced ? null : '纯文本歌词（按时长均分）',
  };

  Widget _buildFallback() {
    final item = ref.read(playerControllerProvider).current;
    final lines = buildFallbackLyricLines(
      title: item?.title ?? '',
      artist: item?.artist ?? '',
      album: item?.album ?? '',
      durationMs: item?.duration.inMilliseconds ?? 0,
      seed: widget.songId,
    );
    return _buildTimed(
      lines: lines,
      hint: '未找到歌词 · 以下为占位歌词',
      onAction: _goSearch,
    );
  }

  Widget _buildTimed({
    required List<LyricLine> lines,
    String? hint,
    VoidCallback? onAction,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final handler = ref.watch(audioHandlerProvider);
    if (_renderedLines != lines) {
      _renderedLines = lines;
      _lastActive = -1;
    }

    return Column(
      children: [
        Expanded(
          child: StreamBuilder<Duration>(
            stream: handler.positionStream,
            builder: (context, snap) {
              final active = _indexAt(lines, snap.data ?? Duration.zero);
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
                itemCount: lines.length,
                itemBuilder: (context, i) {
                  final isActive = i == active;
                  return AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: TextStyle(
                      fontSize: isActive ? 17.5 : 15,
                      fontWeight: isActive
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: isActive ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    child: Text(
                      lines[i].text.isEmpty ? '…' : lines[i].text,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (hint != null || onAction != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                if (onAction != null)
                  FilledButton.tonalIcon(
                    onPressed: onAction,
                    icon: const Icon(Icons.search, size: 16),
                    label: const Text('搜索歌词'),
                  ),
                if (hint != null)
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void _goSearch() => context.push('/lyrics-search');
}
