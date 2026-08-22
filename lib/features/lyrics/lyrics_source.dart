import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 歌词候选（搜索结果）
class LyricCandidate {
  const LyricCandidate({
    required this.title,
    required this.artist,
    this.album,
    this.content,
    this.duration,
    this.source,
    this.synced = true,
  });

  final String title;
  final String artist;
  final String? album;

  /// 歌词内容：优先 LRC（带时间戳）；纯文本歌词保持原文（synced=false）
  final String? content;

  /// 歌曲时长（秒），用于匹配与置信度判断
  final int? duration;

  /// 来源标识：LRCLIB / lyrics.ovh / network（network 为本地缓存标签）
  final String? source;

  /// 是否带时间轴（同步歌词）。纯文本为 false，不能逐句高亮。
  final bool synced;
}

/// 可插拔歌词源（claude.md §13）
///
/// 歌词搜索是本应用唯一允许联网的功能；API 失败必须静默降级，
/// 绝不影响本地音频播放（claude.md §32）。
abstract class LyricsSource {
  Future<List<LyricCandidate>> search({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  });
}

/// Primary：LRCLIB（https://lrclib.net/api）
/// 返回结构含 syncedLyrics（LRC）与 plainLyrics，优先使用同步歌词。
class LrcLibLyricsSource implements LyricsSource {
  LrcLibLyricsSource({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _base = 'https://lrclib.net/api';
  static const _userAgent = 'AjaxMusic/0.1 (Local-first Android music player)';

  @override
  Future<List<LyricCandidate>> search({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    final uri = Uri.parse('$_base/search').replace(
      queryParameters: {
        'track_name': title,
        if (artist.trim().isNotEmpty) 'artist_name': artist.trim(),
        if (album != null && album.trim().isNotEmpty)
          'album_name': album.trim(),
        if (durationSeconds != null && durationSeconds > 0)
          'duration': '$durationSeconds',
      },
    );

    final resp = await _client
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) return const [];

    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! List) return const [];

    final candidates = data.map((e) {
      final synced = (e['syncedLyrics'] as String?)?.trim() ?? '';
      final plain = (e['plainLyrics'] as String?)?.trim() ?? '';
      final content = synced.isNotEmpty ? synced : plain;
      return LyricCandidate(
        title: (e['trackName'] as String?)?.trim() ?? title,
        artist: (e['artistName'] as String?)?.trim() ?? artist,
        album: e['albumName'] as String?,
        content: content.isEmpty ? null : content,
        duration: (e['duration'] as num?)?.toInt(),
        source: 'LRCLIB',
        synced: synced.isNotEmpty,
      );
    }).toList();
    if (candidates.isNotEmpty) return candidates;

    // Search can miss exact metadata. Try LRCLIB's exact-match endpoint once
    // before allowing the independent fallback source to take over.
    final exactUri = Uri.parse('$_base/get').replace(
      queryParameters: {
        'track_name': title,
        if (artist.trim().isNotEmpty) 'artist_name': artist.trim(),
        if (album != null && album.trim().isNotEmpty)
          'album_name': album.trim(),
        if (durationSeconds != null && durationSeconds > 0)
          'duration': '$durationSeconds',
      },
    );
    final exact = await _client
        .get(exactUri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 8));
    if (exact.statusCode != 200) return const [];
    final e = jsonDecode(utf8.decode(exact.bodyBytes));
    if (e is! Map) return const [];
    final synced = (e['syncedLyrics'] as String?)?.trim() ?? '';
    final plain = (e['plainLyrics'] as String?)?.trim() ?? '';
    final content = synced.isNotEmpty ? synced : plain;
    if (content.isEmpty) return const [];
    return [
      LyricCandidate(
        title: (e['trackName'] as String?)?.trim() ?? title,
        artist: (e['artistName'] as String?)?.trim() ?? artist,
        album: e['albumName'] as String?,
        content: content,
        duration: (e['duration'] as num?)?.toInt(),
        source: 'LRCLIB',
        synced: synced.isNotEmpty,
      ),
    ];
  }
}

/// Fallback：lyrics.ovh（https://api.lyrics.ovh/v1/{artist}/{title}）
/// 仅纯文本歌词；转换为 [00:00.00] 行式以便统一展示。
class LyricsOvhSource implements LyricsSource {
  LyricsOvhSource({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<LyricCandidate>> search({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    if (title.trim().isEmpty || artist.trim().isEmpty) return const [];
    final uri = Uri.parse(
      'https://api.lyrics.ovh/v1/${Uri.encodeComponent(artist)}/${Uri.encodeComponent(title)}',
    );
    final resp = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) return const [];

    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    final lyrics = (data['lyrics'] as String?)?.trim() ?? '';
    if (lyrics.isEmpty) return const [];

    // 纯文本歌词：保持原文，不伪造时间标签（synced=false，仅静态展示）
    return [
      LyricCandidate(
        title: title,
        artist: artist,
        album: album,
        content: lyrics,
        duration: durationSeconds,
        source: 'lyrics.ovh',
        synced: false,
      ),
    ];
  }
}

/// 组合源：Primary = LRCLIB，无结果/失败时 Fallback = lyrics.ovh（claude.md §13）
class CompositeLyricsSource implements LyricsSource {
  const CompositeLyricsSource();

  @override
  Future<List<LyricCandidate>> search({
    required String title,
    required String artist,
    String? album,
    int? durationSeconds,
  }) async {
    final merged = <LyricCandidate>[];
    final seen = <String>{};

    void addAll(List<LyricCandidate> list) {
      for (final candidate in list) {
        final key = [
          candidate.title.trim().toLowerCase(),
          candidate.artist.trim().toLowerCase(),
          (candidate.album ?? '').trim().toLowerCase(),
          (candidate.content ?? '').trim().toLowerCase(),
          candidate.synced,
          candidate.source ?? '',
        ].join('|');
        if (seen.add(key)) merged.add(candidate);
      }
    }

    Future<List<LyricCandidate>> safeSearch(
      Future<List<LyricCandidate>> Function() run,
    ) async {
      try {
        return await run();
      } catch (_) {
        return const [];
      }
    }

    final primary = LrcLibLyricsSource();
    final fallback = LyricsOvhSource();
    final results = await Future.wait([
      safeSearch(
        () => primary.search(
          title: title,
          artist: artist,
          album: album,
          durationSeconds: durationSeconds,
        ),
      ),
      safeSearch(
        () => fallback.search(
          title: title,
          artist: artist,
          album: album,
          durationSeconds: durationSeconds,
        ),
      ),
    ]);
    addAll(results[0]);
    addAll(results[1]);
    return merged;
  }
}
