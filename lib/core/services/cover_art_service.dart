import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../features/lyrics/lyrics_title_utils.dart';

/// 封面获取结果（含来源，UI/调用方无需关心具体数据源）。
///
/// source：embedded | musicbrainz | itunes
class CoverArtResult {
  const CoverArtResult({
    required this.bytes,
    required this.source,
    this.sourceUrl,
  });

  final Uint8List bytes;
  final String source;
  final String? sourceUrl;
}

/// 网络封面服务：MusicBrainz → iTunes 多数据源兜底。
///
/// 设计约束：
/// - 只做网络兜底，失败抛给调用方处理，绝不影响本地播放；
/// - 遵守 MusicBrainz 限流（≥1.1s/请求），带 User-Agent；
/// - 匹配必须达到置信阈值，避免配错封面；
/// - 同一首歌的进行中请求会复用同一个 Future（in-memory 去重）。
class CoverArtService {
  CoverArtService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _musicBrainzBase = 'https://musicbrainz.org/ws/2';
  static const _coverArtBase = 'https://coverartarchive.org';
  static const _itunesBase = 'https://itunes.apple.com/search';
  static const _userAgent =
      'AjaxMusic/0.1 (Android local music player; +https://github.com/ajax-music)';
  static const _apiInterval = Duration(milliseconds: 1100);
  static const _timeout = Duration(seconds: 8);
  static const _coverTimeout = Duration(seconds: 10);
  static const _maxCoverBytes = 3 * 1024 * 1024;

  DateTime _lastRequest = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _serialQueue = Future.value();
  final Map<String, Future<CoverArtResult?>> _inFlight = {};

  /// 串行化所有外部请求，保证限流准确（后台 worker 也不会并发打 API）
  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> _throttle() async {
    final now = DateTime.now();
    final wait = _apiInterval - now.difference(_lastRequest);
    if (wait > Duration.zero) {
      await Future<void>.delayed(wait);
    }
    _lastRequest = DateTime.now();
  }

  Future<http.Response> _get(Uri uri, {Duration? timeout}) async {
    await _throttle();
    return _client
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(timeout ?? _timeout);
  }

  /// 获取封面：
  /// - 找不到匹配（404/无结果）返回 null；
  /// - 网络错误/超时抛异常（由调用方记录 failed 状态）；
  /// - 同一首歌的并发请求复用同一个 Future，避免重复请求。
  Future<CoverArtResult?> fetchCover({
    required String title,
    required String artist,
    String? album,
    int? durationMs,
  }) {
    final meta = resolveCoverQueryMetadata(
      title: title,
      artist: artist,
      album: album,
    );
    final bucket = (durationMs ?? 0) ~/ 60000;
    final key = [
      normalizeCoverText(meta.artist),
      normalizeCoverText(meta.title),
      normalizeCoverText(meta.album ?? ''),
      bucket,
    ].join('|');
    return _inFlight.putIfAbsent(key, () {
      final future = _serialized(
        () => _fetchCoverInner(
          title: meta.title,
          artist: meta.artist,
          album: meta.album,
          durationMs: durationMs,
        ),
      );
      future.whenComplete(() => _inFlight.remove(key));
      return future;
    });
  }

  Future<CoverArtResult?> _fetchCoverInner({
    required String title,
    required String artist,
    String? album,
    int? durationMs,
  }) async {
    final meta = resolveCoverQueryMetadata(
      title: title,
      artist: artist,
      album: album,
    );

    // ① MusicBrainz：先按 Artist + Track Title（可带 Album）搜 recording
    try {
      final queries = buildMusicBrainzQueries(
        title: meta.title,
        artist: meta.artist,
        album: meta.album,
      );
      final seenQueries = <String>{};
      for (final q in queries) {
        if (!seenQueries.add(q)) continue;
        final recordings = await _searchRecordings(q);
        if (recordings.isEmpty) continue;
        final best = pickBestCoverMatch(
          recordings,
          title: meta.title,
          artist: meta.artist,
          album: meta.album,
          durationMs: durationMs,
        );
        if (best == null) continue;
        final result = await _downloadCover(best);
        if (result != null) return result;
        // 封面 404：继续尝试下一个候选查询
      }

      // ② MusicBrainz：recording 没匹配到，再按 Artist + Album 搜 release
      final releaseResult = await _fetchFromMusicBrainzRelease(
        artist: meta.artist,
        album: meta.album,
      );
      if (releaseResult != null) return releaseResult;
    } catch (_) {
      // MusicBrainz 网络失败 / 超时：静默降级到 iTunes
    }

    // ③ 兜底：Apple iTunes Search
    return _fetchFromItunes(
      title: meta.title,
      artist: meta.artist,
      album: meta.album,
      durationMs: durationMs,
    );
  }

  Future<List<RecordingInfo>> _searchRecordings(String query) async {
    final uri = Uri.parse('$_musicBrainzBase/recording').replace(
      queryParameters: {'query': query, 'fmt': 'json', 'limit': '10'},
    );
    final resp = await _get(uri);
    if (resp.statusCode != 200) return const [];
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map) return const [];
    return parseRecordings(data.cast<String, dynamic>());
  }

  /// MusicBrainz release 搜索（Artist + Album 兜底）
  Future<CoverArtResult?> _fetchFromMusicBrainzRelease({
    required String artist,
    required String? album,
  }) async {
    if (artist.isEmpty || album == null || album.isEmpty) return null;
    final query = 'release:${_quote(album)} AND artist:${_quote(artist)}';
    final uri = Uri.parse('$_musicBrainzBase/release').replace(
      queryParameters: {'query': query, 'fmt': 'json', 'limit': '10'},
    );
    final resp = await _get(uri);
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map) return null;
    final releases = parseReleases(data.cast<String, dynamic>());
    final best = pickBestReleaseMatch(
      releases,
      artist: artist,
      album: album,
    );
    if (best == null) return null;
    return _downloadReleaseCover(best);
  }

  Future<CoverArtResult?> _fetchFromItunes({
    required String title,
    required String artist,
    String? album,
    int? durationMs,
  }) async {
    final term = [artist, title].where((s) => s.isNotEmpty).join(' ');
    final uri = Uri.parse(_itunesBase).replace(
      queryParameters: {'term': term, 'entity': 'song', 'limit': '25'},
    );
    final resp = await _get(uri);
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map) return null;
    final tracks = parseItunesResults(data.cast<String, dynamic>());
    final best = pickBestItunesMatch(
      tracks,
      title: title,
      artist: artist,
      album: album,
      durationMs: durationMs,
    );
    if (best == null || best.artworkUrl == null) return null;
    return _tryDownloadCoverSizes(
      [best.artworkUrl!],
      source: 'itunes',
    );
  }

  /// Cover Art Archive 下载：优先高质量 front cover（1200 > 500 > 250）
  Future<CoverArtResult?> _downloadCover(RecordingInfo recording) async {
    final rg = recording.releaseGroupId;
    if (rg != null) {
      final r = await _tryDownloadCoverSizes(
        _coverUrls('release-group', rg),
        source: 'musicbrainz',
      );
      if (r != null) return r;
    }
    final rel = recording.releaseId;
    if (rel != null) {
      return _tryDownloadCoverSizes(
        _coverUrls('release', rel),
        source: 'musicbrainz',
      );
    }
    return null;
  }

  Future<CoverArtResult?> _downloadReleaseCover(ReleaseInfo release) async {
    final rg = release.releaseGroupId;
    if (rg != null) {
      final r = await _tryDownloadCoverSizes(
        _coverUrls('release-group', rg),
        source: 'musicbrainz',
      );
      if (r != null) return r;
    }
    return _tryDownloadCoverSizes(
      _coverUrls('release', release.releaseId),
      source: 'musicbrainz',
    );
  }

  List<String> _coverUrls(String kind, String id) => [
    '$_coverArtBase/$kind/$id/front-1200.jpg',
    '$_coverArtBase/$kind/$id/front-500.jpg',
    '$_coverArtBase/$kind/$id/front-250.jpg',
  ];

  Future<CoverArtResult?> _tryDownloadCoverSizes(
    List<String> urls, {
    required String source,
  }) async {
    for (final url in urls) {
      final resp = await _get(Uri.parse(url), timeout: _coverTimeout);
      if (resp.statusCode == 404) continue;
      if (resp.statusCode != 200) {
        throw http.ClientException('Cover download failed: ${resp.statusCode}');
      }
      final bytes = resp.bodyBytes;
      if (bytes.isEmpty || bytes.length > _maxCoverBytes) continue;
      return CoverArtResult(bytes: bytes, source: source, sourceUrl: url);
    }
    return null;
  }

  static String _quote(String value) =>
      '"${value.replaceAll('"', '\\"')}"';

  static String _stripFeat(String value) => value
      .replaceAll(
        RegExp(r'\s+(feat|ft|featuring)\.?\s+.*$', caseSensitive: false),
        ' ',
      )
      .trim();

  static bool _isUnknownAlbum(String album) {
    final a = album.trim().toLowerCase();
    return a.isEmpty ||
        a == '未知专辑' ||
        a == 'unknown' ||
        a == 'unknown album';
  }
}

/// 解析出封面搜索用的有效歌名 / 歌手 / 专辑：
/// - "歌名-歌手" 组合标题拆出真实歌名；
/// - 歌手字段为空或"未知歌手"时，优先用标题里拆出的歌手名；
/// - 专辑为"未知专辑"等占位值时视为没有专辑。
({String title, String artist, String? album}) resolveCoverQueryMetadata({
  required String title,
  required String artist,
  String? album,
}) {
  final split = splitTitleAndArtist(title);
  final queryTitle = split.title.isEmpty ? title.trim() : split.title;
  final queryArtist = (artist.trim().isNotEmpty &&
          !isUnknownArtist(artist.trim()))
      ? artist.trim()
      : (split.artist ?? '');
  final effectiveAlbum =
      (album == null || CoverArtService._isUnknownAlbum(album))
      ? null
      : album.trim();
  return (title: queryTitle, artist: queryArtist, album: effectiveAlbum);
}

/// 生成 MusicBrainz recording 搜索查询列表。
///
/// 处理"歌名-歌手"组合标题：歌手字段为空或"未知歌手"时，
/// 优先使用标题里拆出的歌手名，避免拿占位值去搜导致搜不到。
List<String> buildMusicBrainzQueries({
  required String title,
  required String artist,
  String? album,
}) {
  final meta = resolveCoverQueryMetadata(
    title: title,
    artist: artist,
    album: album,
  );
  final queryTitle = meta.title;
  final queryArtist = meta.artist;
  final effectiveAlbum = meta.album;

  // 歌手查询变体：原始值 + 去掉 feat./ft. 后缀
  final strippedArtist = CoverArtService._stripFeat(queryArtist);
  final artistVariants = <String>{
    queryArtist,
    strippedArtist,
  }.where((s) => s.isNotEmpty && !isUnknownArtist(s)).toList();

  final queries = <String>[];
  void addQuery(String? art, String? alb) {
    final parts = <String>[
      'recording:${CoverArtService._quote(queryTitle)}',
      if (art != null && art.isNotEmpty) 'artist:${CoverArtService._quote(art)}',
      if (alb != null && alb.isNotEmpty) 'release:${CoverArtService._quote(alb)}',
    ];
    queries.add(parts.join(' AND '));
  }

  for (final av in artistVariants) {
    addQuery(av, effectiveAlbum);
    if (effectiveAlbum != null) addQuery(av, null);
  }
  if (artistVariants.isEmpty) {
    addQuery(null, effectiveAlbum);
    addQuery(null, null);
  }
  return queries;
}

/// MusicBrainz 解析出的录音候选（纯数据）
class RecordingInfo {
  const RecordingInfo({
    required this.title,
    required this.artists,
    this.album,
    this.lengthMs,
    this.releaseGroupId,
    this.releaseId,
  });

  final String title;
  final List<String> artists;
  final String? album;
  final int? lengthMs;
  final String? releaseGroupId;
  final String? releaseId;
}

/// 从 MusicBrainz recording 搜索 JSON 中解析候选
List<RecordingInfo> parseRecordings(Map<String, dynamic> json) {
  final list = json['recordings'];
  if (list is! List) return const [];
  return list.map((e) {
    final entry = e as Map<String, dynamic>;
    final artists = _parseArtistCredit(entry);
    final releases = entry['releases'];
    Map<String, dynamic>? release;
    if (releases is List && releases.isNotEmpty) {
      release = releases.first as Map<String, dynamic>;
    }
    final releaseGroup = release?['release-group'] as Map<String, dynamic>?;
    return RecordingInfo(
      title: entry['title'] as String? ?? '',
      artists: artists,
      album: release?['title'] as String?,
      lengthMs: (entry['length'] as num?)?.toInt(),
      releaseGroupId: releaseGroup?['id'] as String?,
      releaseId: release?['id'] as String?,
    );
  }).toList();
}

/// MusicBrainz release 搜索结果（Artist + Album 兜底用）
class ReleaseInfo {
  const ReleaseInfo({
    required this.title,
    required this.artists,
    required this.releaseId,
    this.releaseGroupId,
  });

  final String title;
  final List<String> artists;
  final String releaseId;
  final String? releaseGroupId;
}

/// 从 MusicBrainz release 搜索 JSON 中解析候选
List<ReleaseInfo> parseReleases(Map<String, dynamic> json) {
  final list = json['releases'];
  if (list is! List) return const [];
  return list.map((e) {
    final entry = e as Map<String, dynamic>;
    final releaseGroup = entry['release-group'] as Map<String, dynamic>?;
    return ReleaseInfo(
      title: entry['title'] as String? ?? '',
      artists: _parseArtistCredit(entry),
      releaseId: entry['id'] as String? ?? '',
      releaseGroupId: releaseGroup?['id'] as String?,
    );
  }).toList();
}

List<String> _parseArtistCredit(Map<String, dynamic> entry) {
  final artistCredit = entry['artist-credit'];
  final artists = <String>[];
  if (artistCredit is List) {
    for (final a in artistCredit) {
      final m = a as Map<String, dynamic>;
      final name = m['name'];
      if (name is String && name.isNotEmpty) artists.add(name);
    }
  }
  return artists;
}

/// 在 MusicBrainz release 候选中挑选最可信的一条：
/// 专辑与歌手都必须匹配（Artist + Album 兜底），专辑完全一致优先。
ReleaseInfo? pickBestReleaseMatch(
  List<ReleaseInfo> releases, {
  required String artist,
  required String album,
}) {
  if (artist.isEmpty || album.isEmpty) return null;
  final normArtist = normalizeCoverText(artist);
  final normAlbum = normalizeCoverText(album);
  ReleaseInfo? best;
  var bestScore = -1;
  for (final r in releases) {
    final rAlbum = normalizeCoverText(r.title);
    if (rAlbum.isEmpty || !_normContains(rAlbum, normAlbum)) continue;
    if (!r.artists.any((a) => _normContains(normalizeCoverText(a), normArtist))) {
      continue;
    }
    var score = 20;
    if (rAlbum == normAlbum) score += 20;
    if (r.artists.any((a) => normalizeCoverText(a) == normArtist)) score += 20;
    if (score > bestScore) {
      bestScore = score;
      best = r;
    }
  }
  return best;
}

/// iTunes 搜索结果（纯数据）
class ItunesTrack {
  const ItunesTrack({
    required this.title,
    required this.artist,
    this.album,
    this.lengthMs,
    this.artworkUrl,
  });

  final String title;
  final String artist;
  final String? album;
  final int? lengthMs;

  /// 512px 封面地址（由 artworkUrl100 放大得到）
  final String? artworkUrl;
}

/// 解析 iTunes Search API JSON（artworkUrl100 → 512x512bb）
List<ItunesTrack> parseItunesResults(Map<String, dynamic> json) {
  final list = json['results'];
  if (list is! List) return const [];
  return list.map((e) {
    final m = e as Map<String, dynamic>;
    final art = m['artworkUrl100'] as String? ?? '';
    return ItunesTrack(
      title: m['trackName'] as String? ?? '',
      artist: m['artistName'] as String? ?? '',
      album: m['collectionName'] as String?,
      lengthMs: (m['trackTimeMillis'] as num?)?.toInt(),
      artworkUrl: art.isEmpty
          ? null
          : art.replaceFirst('100x100bb', '512x512bb'),
    );
  }).toList();
}

/// 在 iTunes 候选中挑选最可信的一条（评分规则与 MusicBrainz 一致）
ItunesTrack? pickBestItunesMatch(
  List<ItunesTrack> tracks, {
  required String title,
  required String artist,
  String? album,
  int? durationMs,
}) {
  final meta = resolveCoverQueryMetadata(
    title: title,
    artist: artist,
    album: album,
  );
  final normTitle = normalizeCoverText(meta.title);
  final normArtist = normalizeCoverText(meta.artist);
  final normAlbum = normalizeCoverText(meta.album ?? '');
  final dur = durationMs;

  ItunesTrack? best;
  var bestScore = -1;
  for (final t in tracks) {
    if (normalizeCoverText(t.title) != normTitle) continue;
    var score = 0;
    if (normArtist.isNotEmpty &&
        _normContains(normalizeCoverText(t.artist), normArtist)) {
      score += 30;
    }
    final rAlbum = normalizeCoverText(t.album ?? '');
    if (normAlbum.isNotEmpty &&
        rAlbum.isNotEmpty &&
        _normContains(rAlbum, normAlbum)) {
      score += 15;
    }
    final len = t.lengthMs;
    if (dur != null && dur > 0 && len != null) {
      final diff = (len - dur).abs();
      if (diff <= 5000 || diff <= dur * 0.08) {
        score += 25;
      } else if (diff > dur * 0.5) {
        score -= 30;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      best = t;
    }
  }
  if (bestScore < 25) return null;
  return best;
}

/// 在候选录音中挑选最可信的一条：
/// - 标题规范化后必须完全匹配；
/// - 评分 = 歌手匹配 30 + 专辑匹配 15 + 时长匹配 25，低于 25 分拒绝，
///   避免歌手/时长都不可信时乱配封面。
RecordingInfo? pickBestCoverMatch(
  List<RecordingInfo> recordings, {
  required String title,
  required String artist,
  String? album,
  int? durationMs,
}) {
  RecordingInfo? best;
  var bestScore = -1;
  final normTitle = normalizeCoverText(title);
  final normArtist = normalizeCoverText(artist);
  final normAlbum = album == null || album.trim().isEmpty
      ? ''
      : normalizeCoverText(album);

  for (final r in recordings) {
    if (normalizeCoverText(r.title) != normTitle) continue;
    var score = 0;
    if (normArtist.isNotEmpty &&
        r.artists.any((a) => _normContains(normalizeCoverText(a), normArtist))) {
      score += 30;
    }
    final rAlbum = normalizeCoverText(r.album ?? '');
    if (normAlbum.isNotEmpty &&
        rAlbum.isNotEmpty &&
        _normContains(rAlbum, normAlbum)) {
      score += 15;
    }
    final dur = durationMs;
    final len = r.lengthMs;
    if (dur != null && dur > 0 && len != null) {
      final diff = (len - dur).abs();
      if (diff <= 5000 || diff <= dur * 0.08) {
        score += 25;
      } else if (diff > dur * 0.5) {
        // 时长差异巨大（如长现场版），降权避免配错版本封面
        score -= 30;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      best = r;
    }
  }
  if (bestScore < 25) return null;
  return best;
}

/// 封面文本规范化（标题/歌手/专辑匹配用）：
/// 去括号内容、feat. 后缀、" - 歌手" 后缀、版本标记，统一小写并压缩空白。
String normalizeCoverText(String value) {
  var s = value.trim().toLowerCase();
  s = s.replaceAll(RegExp(r'[\[\(（【].*?[\]\)）】]'), ' ');
  s = s.replaceAll(
    RegExp(r'\s+(feat|ft|featuring)\.?\s+.*$', caseSensitive: false),
    ' ',
  );
  s = s.replaceAll(RegExp(r'\s+[-–—·|~、，,].*$'), ' ');
  s = s.replaceAll(
    RegExp(
      r'\s+[-–—·|~]\s*(remix|live|remastered|deluxe|edition|version|'
      r'acoustic|demo|instrumental)\b.*$',
      caseSensitive: false,
    ),
    ' ',
  );
  s = s.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ');
  return s.trim().replaceAll(RegExp(r'\s+'), ' ');
}

bool _normContains(String a, String b) =>
    a.isNotEmpty && b.isNotEmpty && (a.contains(b) || b.contains(a));

/// 网络封面服务实例（歌词源同款 Provider 模式）
final coverArtServiceProvider = Provider<CoverArtService>(
  (ref) => CoverArtService(),
);
