import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/common/album_art.dart';
import '../../widgets/common/app_back_button.dart';
import 'lyrics_controller.dart';
import 'lyrics_source.dart';

/// 歌词搜索（claude.md §13.1 / §13.2）
/// - 自动搜索结果必须经用户确认后才能保存；
/// - 手动选择保存后（isUserSelected=true）不会被自动搜索覆盖。
class LyricsSearchScreen extends ConsumerStatefulWidget {
  const LyricsSearchScreen({super.key});

  @override
  ConsumerState<LyricsSearchScreen> createState() => _LyricsSearchScreenState();
}

class _LyricsSearchScreenState extends ConsumerState<LyricsSearchScreen> {
  late final TextEditingController _keyword;
  bool _searching = false;
  List<LyricCandidate> _results = const [];
  int _selected = -1;

  @override
  void initState() {
    super.initState();
    final item = ref.read(playerControllerProvider).current;
    _keyword = TextEditingController(
      text: item == null
          ? ''
          : item.artist.trim().isEmpty
          ? item.title
          : '${item.artist} - ${item.title}',
    );
    // 进入页面即按当前歌曲默认搜索一次（claude.md §13：进入播放页自动搜索）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _search();
    });
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final item = ref.read(playerControllerProvider).current;
    if (item == null) return;
    final query = _keyword.text.trim();
    final title = _parseTitle(query, item.title);
    final artist = _parseArtist(query, item.artist);
    setState(() {
      _searching = true;
      _results = const [];
      _selected = -1;
    });
    final results = await ref
        .read(lyricsActionsProvider)
        .search(
          title: title,
          artist: artist,
          album: item.album,
          durationSeconds: item.duration.inSeconds,
        );
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = results;
      _selected = results.isEmpty ? -1 : 0;
    });
  }

  List<String> _queryParts(String query) => query
      .split(RegExp(r'[-–—·|~、，,]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  String _parseTitle(String query, String fallback) {
    if (query.isEmpty) return fallback;
    final parts = _queryParts(query);
    if (parts.length >= 2) return parts.last;
    return query;
  }

  String _parseArtist(String query, String fallback) {
    if (query.isEmpty) return fallback;
    final parts = _queryParts(query);
    if (parts.length >= 2) return parts.first;
    return fallback;
  }

  Future<void> _save() async {
    final item = ref.read(playerControllerProvider).current;
    final songId = int.tryParse(item?.id ?? '');
    if (item == null ||
        songId == null ||
        _selected < 0 ||
        _selected >= _results.length) {
      return;
    }
    await ref
        .read(lyricsActionsProvider)
        .saveSelected(songId, _results[_selected]);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('歌词已保存，后续优先使用你选择的歌词'),
          duration: Duration(seconds: 2),
        ),
      );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/player');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = ref.watch(playerControllerProvider).current;

    return Scaffold(
      appBar: AppBar(title: const Text('搜索歌词'), leading: const AppBackButton()),
      body: item == null
          ? Center(
              child: Text(
                '暂无播放内容',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                // 当前歌曲
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      AlbumArt(
                        seed: item.album.isEmpty ? item.title : item.album,
                        artworkPath: item.artworkPath,
                        size: 44,
                        borderRadius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${item.artist} · ${item.album}',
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
                      Text(
                        '当前歌曲',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),

                // 关键词 + 搜索
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _keyword,
                          decoration: InputDecoration(
                            hintText: '歌名 + 歌手',
                            filled: true,
                            fillColor: scheme.surfaceContainerHighest,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _searching ? null : _search,
                        child: _searching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('搜索'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // 结果
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 48,
                          color: scheme.onSurfaceVariant.withValues(
                            alpha: 0.35,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '未找到歌词',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '歌词会先查本地 .lrc，再查手动保存，最后才用网络搜索。\n同目录的同名 .lrc 文件会被自动发现。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 6,
                    ),
                    child: Text(
                      '搜索结果（${_results.length}）',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ..._results.asMap().entries.map((e) {
                    final c = e.value;
                    final dur = c.duration;
                    final curSeconds = item.duration.inSeconds;
                    final diff = (dur != null && curSeconds > 0)
                        ? dur - curSeconds
                        : null;
                    return InkWell(
                      onTap: () => setState(() => _selected = e.key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    width: 2,
                                    color: _selected == e.key
                                        ? scheme.primary
                                        : scheme.outlineVariant,
                                  ),
                                ),
                                child: _selected == e.key
                                    ? Center(
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.album != null && c.album!.isNotEmpty
                                        ? '${c.artist} · ${c.album}'
                                        : c.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      // 同步/纯文本 标记
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (c.synced
                                                      ? scheme.primary
                                                      : scheme.onSurfaceVariant)
                                                  .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          c.synced ? '同步' : '纯文本',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: c.synced
                                                ? scheme.primary
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        c.source ?? '',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        dur != null
                                            ? '时长 ${Formatters.duration(Duration(seconds: dur))}'
                                            : '时长未知',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (diff != null && diff.abs() <= 2)
                                        Text(
                                          '✓ 与当前接近',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: scheme.primary,
                                          ),
                                        )
                                      else if (diff != null)
                                        Text(
                                          '差 ${diff > 0 ? '+' : ''}${diff}s',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: FilledButton.icon(
                      onPressed: _selected < 0 ? null : _save,
                      icon: const Icon(Icons.check),
                      label: const Text('保存歌词'),
                    ),
                  ),
                ],

                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 20, 32, 0),
                  child: Text(
                    '歌词搜索需要联网，其余所有功能完全离线。\n歌词优先级：本地 LRC > 手动选择 > 网络搜索',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
