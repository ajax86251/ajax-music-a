import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/audio_controller.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../widgets/song_tile.dart';
import '../library/library_controller.dart';

/// 全局搜索（claude.md §11 / §29：基于数据库索引，实时过滤，不重新扫描磁盘）
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  static const _hot = [
    '周杰伦',
    'Taylor Swift',
    '海阔天空',
    'Shape of You',
    '陈奕迅',
    '后来',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: false,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索歌曲 / 歌手 / 专辑',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                        },
                      ),
                filled: true,
                fillColor: scheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? _buildSuggestions(scheme)
                : _buildResults(scheme),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Text(
            '热门搜索',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _hot
                .map(
                  (h) => ActionChip(
                    label: Text(h),
                    avatar: const Icon(
                      Icons.local_fire_department,
                      size: 16,
                      color: Colors.orange,
                    ),
                    onPressed: () {
                      _controller.text = h;
                      setState(() => _query = h);
                    },
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            '搜索基于本地数据库索引（Drift SQLite），\n不会重新扫描磁盘',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: scheme.onSurfaceVariant,
              height: 1.7,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResults(ColorScheme scheme) {
    final results = ref.watch(searchSongsProvider(_query));
    return results.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('搜索失败：$e')),
      data: (songs) {
        if (songs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off,
                  size: 56,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                ),
                const SizedBox(height: 12),
                Text(
                  '没有找到「$_query」',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Text(
                  '换个关键词试试',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Text(
                '单曲（${songs.length}）',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: songs.length,
                itemBuilder: (context, i) {
                  final song = songs[i];
                  return SongTile(
                    song: song,
                    onTap: () => _play(context, ref, songs, i),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _play(BuildContext context, WidgetRef ref, List<Song> songs, int index) {
    ref
        .read(playerControllerProvider.notifier)
        .playQueue(songs.map(playableFromSong).toList(), startIndex: index);
    context.push('/player');
  }
}
