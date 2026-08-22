import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/audio_state.dart';
import '../../data/data_providers.dart';
import '../settings/settings_controller.dart';
import 'lrc_parser.dart';
import 'lyrics_priority.dart';
import 'lyrics_source.dart';
import 'lyrics_title_utils.dart';

/// 歌曲歌词（已解析；来源：local | tag | manual | network）
final lyricsProvider = FutureProvider.family<LrcDocument?, int>((
  ref,
  songId,
) async {
  final repo = ref.watch(libraryRepositoryProvider);
  final row = await repo.getLyrics(songId);
  if (row == null) return null;
  var doc = LrcParser.parse(
    row.content,
    source: row.source,
    isUserSelected: row.isUserSelected,
  );
  // 纯文本歌词：按歌曲时长均分时间轴（参考 Windows 版），保证可逐句高亮
  if (!doc.synced && doc.lines.isNotEmpty) {
    final song = await repo.songById(songId);
    doc = distributePlainText(
      doc,
      Duration(milliseconds: song?.durationMs ?? 0),
    );
  }
  return doc;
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

  /// 预取接下来几首歌的歌词（参考 Windows 版：播放时后台静默预取，
  /// 已有歌词或关闭自动搜索时跳过）
  Future<void> prefetch(List<PlayableItem> items, {int count = 3}) async {
    if (!_ref.read(settingsControllerProvider).autoLyric) return;
    final repo = _ref.read(libraryRepositoryProvider);
    for (final item in items.take(count)) {
      final songId = int.tryParse(item.id);
      if (songId == null || songId <= 0) continue;
      try {
        if (await repo.getLyrics(songId) != null) continue;
        await autoFetchAndCache(
          songId: songId,
          title: item.title,
          artist: item.artist,
          album: item.album,
          durationSeconds: item.duration.inSeconds,
        );
      } catch (_) {
        // 单曲失败静默忽略，不影响播放
      }
    }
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
    final strippedTitle = _stripDecorators(title);
    final strippedArtist = _stripDecorators(artist);
    final split = splitTitleAndArtist(title);

    // 参考 Windows 版 titleCandidates：
    // "歌名-歌手" 组合标题会拆出真实歌名；歌手缺失时再按纯歌名 + 时长兜底
    final variants = <({String title, String artist, String? album})>[
      (title: title, artist: artist, album: album),
      (title: strippedTitle, artist: strippedArtist, album: album),
      // 拆出的真实歌名（分隔符两侧不要求有空格："月半小夜曲-李克勤"）
      if (split.title.isNotEmpty)
        (title: split.title, artist: artist, album: album),
      // 同时把拆出的后半段当作歌手再搜一次
      if (split.title.isNotEmpty &&
          split.artist != null &&
          split.artist!.isNotEmpty)
        (title: split.title, artist: split.artist!, album: album),
      // 歌手缺失/不可信时，纯歌名 + 时长匹配
      if (isUnknownArtist(strippedArtist))
        for (final t in titleOnlyCandidates(title))
          (title: t, artist: '', album: album),
    ];

    // 去重变体，避免同一组合重复请求
    final seenVariants = <String>{};
    final uniqueVariants = <({String title, String artist, String? album})>[];
    for (final v in variants) {
      final key =
          '${v.title.trim().toLowerCase()}|'
          '${v.artist.trim().toLowerCase()}|'
          '${v.album ?? ''}';
      if (seenVariants.add(key)) uniqueVariants.add(v);
    }

    final merged = <LyricCandidate>[];
    final seen = <String>{};
    for (final variant in uniqueVariants) {
      final t = variant.title.trim();
      final a = variant.artist.trim();
      if (t.isEmpty) continue;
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
