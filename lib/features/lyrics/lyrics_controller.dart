import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/data_providers.dart';
import 'lrc_parser.dart';
import 'lyrics_priority.dart';
import 'lyrics_source.dart';

/// 歌曲歌词（已解析；来源：local | network | manual）
final lyricsProvider = FutureProvider.family<LrcDocument?, int>((
  ref,
  songId,
) async {
  final row = await ref.watch(libraryRepositoryProvider).getLyrics(songId);
  if (row == null) return null;
  return LrcParser.parse(
    row.content,
    source: row.source,
    isUserSelected: row.isUserSelected,
  );
});

/// 歌词源实例（Primary=LRCLIB，Fallback=lyrics.ovh，claude.md §13）
final lyricsSourceProvider = Provider<LyricsSource>(
  (ref) => const CompositeLyricsSource(),
);

/// 歌词操作：搜索 / 自动获取 / 手动保存
class LyricsActions {
  LyricsActions(this._ref);

  final Ref _ref;

  Future<List<LyricCandidate>> search({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) {
    return _searchWithVariants(
      title: title,
      artist: artist,
      album: album,
      durationSeconds: durationSeconds,
    );
  }

  /// 进入播放页自动搜索：从网络候选中挑出最可信的一条自动缓存。
  /// 本地 .lrc 始终优先；自动结果只在评分足够时落库，避免误配。
  Future<bool> autoFetchAndCache({
    required int songId,
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    final results = await search(
      title: title,
      artist: artist,
      album: album,
      durationSeconds: durationSeconds,
    );
    if (results.isEmpty) return false;

    final best = pickBestAutoCandidate(
      results,
      title: title,
      artist: artist,
      album: album,
      durationSeconds: durationSeconds,
    );
    if (best == null || best.content == null) return false;

    await _ref
        .read(libraryRepositoryProvider)
        .saveLyrics(
          songId,
          best.content!,
          source: best.source ?? 'network',
          isUserSelected: false,
        );
    _ref.invalidate(lyricsProvider);
    return true;
  }

  /// 用户手动选择并保存（source=manual）
  Future<void> saveSelected(int songId, LyricCandidate candidate) async {
    final content = candidate.content;
    if (content == null || content.trim().isEmpty) return;
    await _ref
        .read(libraryRepositoryProvider)
        .saveLyrics(songId, content, source: 'manual', isUserSelected: true);
    _ref.invalidate(lyricsProvider);
  }

  Future<List<LyricCandidate>> _searchWithVariants({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    final source = _ref.read(lyricsSourceProvider);
    final variants = <({String title, String artist, String? album})>[
      (title: title, artist: artist, album: album),
      (
        title: _stripDecorators(title),
        artist: _stripDecorators(artist),
        album: album,
      ),
      (
        title: _stripDecorators(title)
            .split(RegExp(r'\s[-–—·]\s'))
            .first
            .trim(),
        artist: artist,
        album: album,
      ),
    ];
    final merged = <LyricCandidate>[];
    final seen = <String>{};
    for (final variant in variants) {
      final t = variant.title.trim();
      final a = variant.artist.trim();
      if (t.isEmpty || a.isEmpty) continue;
      try {
        final results = await source.search(
          title: t,
          artist: a,
          album: variant.album,
          durationSeconds: durationSeconds,
        );
        for (final candidate in results) {
          final key = [
            candidate.title.trim().toLowerCase(),
            candidate.artist.trim().toLowerCase(),
            (candidate.album ?? '').trim().toLowerCase(),
            (candidate.content ?? '').trim().toLowerCase(),
            candidate.synced,
            candidate.source ?? '',
          ].join('|');
          if (seen.add(key)) {
            merged.add(candidate);
          }
        }
        if (merged.length >= 8) break;
      } catch (_) {}
    }
    return merged;
  }

  String _stripDecorators(String value) {
    return value
        .replaceAll(RegExp(r'[\[\(（【].*?[\]\)）】]'), ' ')
        .replaceAll(
          RegExp(r'\s+(feat|ft|featuring)\.?\s+.*$', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'\s+[-–—·]\s+.*$'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

final lyricsActionsProvider = Provider<LyricsActions>(
  (ref) => LyricsActions(ref),
);
