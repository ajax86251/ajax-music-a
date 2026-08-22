import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../audio/audio_state.dart';
import '../../core/services/saf_service.dart';
import '../../features/lyrics/lyrics_priority.dart';
import '../database/app_database.dart';

/// 专辑聚合（UI 展示用）
class AlbumGroup {
  const AlbumGroup({
    required this.name,
    required this.artist,
    required this.count,
    this.artworkPath,
  });

  final String name;
  final String artist;
  final int count;

  /// 该专辑下第一首有封面的歌曲封面路径（内嵌或网络缓存）
  final String? artworkPath;
}

/// 歌手聚合（UI 展示用）
class ArtistGroup {
  const ArtistGroup({required this.name, required this.count});

  final String name;
  final int count;
}

/// 歌单 + 歌曲数（UI 展示用）
class PlaylistWithCount {
  const PlaylistWithCount({required this.playlist, required this.songCount});

  final Playlist playlist;
  final int songCount;
}

/// 音乐库统计（claude.md §12 / §31 / §46）
class LibraryStats {
  const LibraryStats({
    this.songCount = 0,
    this.albumCount = 0,
    this.artistCount = 0,
    this.folderCount = 0,
    this.totalDurationMs = 0,
    this.totalSize = 0,
    this.totalPlays = 0,
  });

  final int songCount;
  final int albumCount;
  final int artistCount;
  final int folderCount;
  final int totalDurationMs;
  final int totalSize;
  final int totalPlays;

  Duration get totalDuration => Duration(milliseconds: totalDurationMs);
}

/// 一次扫描的结果摘要
class ScanSummary {
  const ScanSummary({
    required this.added,
    required this.updated,
    required this.failed,
    this.errors = const [],
  });

  final int added;
  final int updated;
  final int failed;
  final List<String> errors;
}

/// Song 行 → 可播放条目（播放器与库的转换点）
PlayableItem playableFromSong(Song s) => PlayableItem(
  id: s.id.toString(),
  title: s.title.isEmpty ? s.fileName : s.title,
  artist: s.artist,
  album: s.album,
  duration: Duration(milliseconds: s.durationMs),
  uri: s.uri,
  artworkPath: s.artworkPath,
  isFavorite: s.isFavorite,
);

/// 音乐库仓库：数据库 + SAF 扫描的唯一入口（claude.md §34 架构图 Library Repository）
class LibraryRepository {
  LibraryRepository(this._db, this._saf);

  final AppDatabase _db;
  final SafService _saf;

  // ---------- 文件夹 ----------

  Future<List<Folder>> folders() => _db.select(_db.folders).get();

  Future<Folder> addFolder(String uri, String name) async {
    final existing = await (_db.select(
      _db.folders,
    )..where((f) => f.uri.equals(uri))).getSingleOrNull();
    if (existing != null) return existing;

    final id = await _db
        .into(_db.folders)
        .insert(
          FoldersCompanion.insert(
            uri: uri,
            name: name,
            dateAdded: DateTime.now(),
          ),
        );
    return (await (_db.select(
      _db.folders,
    )..where((f) => f.id.equals(id))).getSingle());
  }

  /// 增量扫描：新增插入、变更更新、缺失文件从库中移除（claude.md §27）
  Future<ScanSummary> scanFolder(int folderId) async {
    final folder = await (_db.select(
      _db.folders,
    )..where((f) => f.id.equals(folderId))).getSingle();

    // 1. 权限校验（claude.md §3.4）
    if (!await _saf.hasPermission(folder.uri)) {
      throw StateError('文件夹权限已失效，请重新添加');
    }

    // 2. 遍历 + 读取元数据（原生层完成，content:// 直读）
    final files = await _saf.scanFolder(folder.uri);

    // 3. 与数据库对比，增量更新
    final artworkDir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'artwork'),
    );
    await artworkDir.create(recursive: true);

    final existingSongs = await (_db.select(
      _db.songs,
    )..where((s) => s.folderId.equals(folderId))).get();
    final existingUris = existingSongs.map((s) => s.uri).toSet();
    final seen = <String>{};
    var added = 0, updated = 0, failed = 0;
    final errors = <String>[];

    for (final f in files) {
      seen.add(f.uri);
      try {
        final title = _cleanTitle(f.title, f.name);
        final existing = await (_db.select(
          _db.songs,
        )..where((s) => s.uri.equals(f.uri))).getSingleOrNull();

        String? artworkPath = existing?.artworkPath;
        if (f.artwork != null && f.artwork!.isNotEmpty) {
          final file = File(
            p.join(artworkDir.path, 'art_${f.uri.hashCode}.img'),
          );
          await file.writeAsBytes(f.artwork!, flush: true);
          artworkPath = file.path;
        }

        int songId;
        if (existing == null) {
          songId = await _db
              .into(_db.songs)
              .insert(
                SongsCompanion.insert(
                  uri: f.uri,
                  fileName: f.name,
                  title: title,
                  folderId: folderId,
                  dateAdded: DateTime.now(),
                  dateModified: DateTime.fromMillisecondsSinceEpoch(
                    f.lastModified,
                  ),
                  artist: Value(f.artist ?? ''),
                  album: Value(f.album ?? ''),
                  albumArtist: Value(f.albumArtist ?? ''),
                  genre: Value(f.genre ?? ''),
                  trackNumber: Value(f.trackNumber),
                  discNumber: Value(f.discNumber),
                  durationMs: Value(f.durationMs),
                  fileSize: Value(f.size),
                  artworkPath: Value(artworkPath),
                ),
              );
          added++;
        } else {
          songId = existing.id;
          await (_db.update(
            _db.songs,
          )..where((s) => s.uri.equals(f.uri))).write(
            SongsCompanion(
              fileName: Value(f.name),
              title: Value(title),
              artist: Value(f.artist ?? ''),
              album: Value(f.album ?? ''),
              albumArtist: Value(f.albumArtist ?? ''),
              genre: Value(f.genre ?? ''),
              trackNumber: Value(f.trackNumber),
              discNumber: Value(f.discNumber),
              durationMs: Value(f.durationMs),
              fileSize: Value(f.size),
              artworkPath: Value(artworkPath),
              dateModified: Value(
                DateTime.fromMillisecondsSinceEpoch(f.lastModified),
              ),
              folderId: Value(folderId),
            ),
          );
          updated++;
        }

        if (f.metadataError != null && f.metadataError!.trim().isNotEmpty) {
          errors.add('${f.name}: ${f.metadataError}');
        }

        // 边车 .lrc 歌词入库（source=local，按优先级保存，claude.md §13.3）
        final lrcUri = f.lrcUri;
        if (lrcUri != null && lrcUri.isNotEmpty) {
          final content = await _saf.readTextFile(lrcUri);
          if (content != null && content.trim().isNotEmpty) {
            await saveLyrics(songId, content, source: 'local');
          } else {
            errors.add('${f.name}: 边车歌词读取失败');
          }
        }

        // 内嵌歌词入库（source=tag；优先级：本地 .lrc > 手动 > 内嵌 > 网络，
        // 参考 Windows 版：侧车 .lrc > 内嵌歌词 > 在线歌词）
        final embedded = f.embeddedLyrics;
        if (embedded != null && embedded.trim().isNotEmpty) {
          await saveLyrics(songId, embedded, source: 'tag');
        }
      } catch (e) {
        failed++; // 单文件失败不影响整体（claude.md §32）
        if (errors.length < 8) {
          errors.add('${f.name}: $e');
        }
      }
    }

    // 4. 移除已不存在的文件（仅清索引）
    final missing = existingUris.difference(seen);
    if (missing.isNotEmpty) {
      await (_db.delete(_db.songs)..where((s) => s.uri.isIn(missing))).go();
    }

    await (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
      FoldersCompanion(lastScanned: Value(DateTime.now())),
    );

    return ScanSummary(
      added: added,
      updated: updated,
      failed: failed,
      errors: errors,
    );
  }

  /// 移除文件夹：只删库中索引 + 释放权限，不删设备文件（claude.md §28）
  Future<void> removeFolder(int folderId) async {
    final folder = await (_db.select(
      _db.folders,
    )..where((f) => f.id.equals(folderId))).getSingleOrNull();
    await (_db.delete(
      _db.folders,
    )..where((f) => f.id.equals(folderId))).go(); // 级联删除 songs
    if (folder != null) {
      try {
        await _saf.releasePermission(folder.uri);
      } catch (_) {}
    }
  }

  // ---------- 歌曲查询 ----------

  Future<List<Song>> allSongs() => (_db.select(
    _db.songs,
  )..orderBy([(s) => OrderingTerm.desc(s.dateAdded)])).get();

  Future<List<Song>> songsByAlbum(String album) =>
      (_db.select(_db.songs)
            ..where((s) => s.album.equals(album))
            ..orderBy([(s) => OrderingTerm.asc(s.trackNumber)]))
          .get();

  Future<List<Song>> songsByArtist(String artist) =>
      (_db.select(_db.songs)
            ..where((s) => s.artist.equals(artist))
            ..orderBy([
              (s) => OrderingTerm.asc(s.album),
              (s) => OrderingTerm.asc(s.trackNumber),
            ]))
          .get();

  Future<List<Song>> favorites() =>
      (_db.select(_db.songs)
            ..where((s) => s.isFavorite.equals(true))
            ..orderBy([(s) => OrderingTerm.desc(s.lastPlayed)]))
          .get();

  Future<List<Song>> recent(int limit) =>
      (_db.select(_db.songs)
            ..where((s) => s.lastPlayed.isNotNull())
            ..orderBy([(s) => OrderingTerm.desc(s.lastPlayed)])
            ..limit(limit))
          .get();

  Future<Song?> songById(int id) =>
      (_db.select(_db.songs)..where((s) => s.id.equals(id))).getSingleOrNull();

  /// 尚未获得封面的歌曲（内嵌 / 同目录封面 / 网络封面都没有）
  Future<List<Song>> songsWithoutArtwork() async {
    final songs = await allSongs();
    return songs
        .where((s) => s.artworkPath == null || s.artworkPath!.isEmpty)
        .toList();
  }

  /// 写入某首歌的封面路径（网络封面下载成功后调用）
  Future<void> setSongArtwork(int songId, String path) async {
    await (_db.update(_db.songs)..where((s) => s.id.equals(songId))).write(
      SongsCompanion(artworkPath: Value(path)),
    );
  }

  // ---------- 网络封面缓存状态（cover_art_cache） ----------

  Future<CoverCacheData?> coverCacheByKey(String key) =>
      (_db.select(_db.coverCache)..where((c) => c.cacheKey.equals(key)))
          .getSingleOrNull();

  Future<List<CoverCacheData>> allCoverCache() =>
      (_db.select(_db.coverCache)).get();

  Future<void> saveCoverCache({
    required String cacheKey,
    required String status,
    String? filePath,
  }) async {
    final now = DateTime.now();
    final existing =
        await (_db.select(_db.coverCache)
              ..where((c) => c.cacheKey.equals(cacheKey)))
            .getSingleOrNull();
    if (existing == null) {
      await _db.into(_db.coverCache).insert(
        CoverCacheCompanion.insert(
          cacheKey: cacheKey,
          status: status,
          filePath: Value(filePath),
          updatedAt: now,
        ),
      );
    } else {
      await (_db.update(_db.coverCache)
            ..where((c) => c.cacheKey.equals(cacheKey)))
          .write(
            CoverCacheCompanion(
              status: Value(status),
              filePath: Value(filePath),
              updatedAt: Value(now),
            ),
          );
    }
  }

  /// 数据库索引搜索（claude.md §29：搜索不重新扫描磁盘）
  Future<List<Song>> search(String query) {
    final q = query.trim();
    if (q.isEmpty) return Future.value(const []);
    final like = '%$q%';
    return (_db.select(_db.songs)
          ..where(
            (s) =>
                s.title.like(like) |
                s.artist.like(like) |
                s.album.like(like) |
                s.fileName.like(like),
          )
          ..orderBy([(s) => OrderingTerm.asc(s.title)])
          ..limit(200))
        .get();
  }

  Future<void> setFavorite(int songId, bool value) async {
    await (_db.update(_db.songs)..where((s) => s.id.equals(songId))).write(
      SongsCompanion(isFavorite: Value(value)),
    );
  }

  /// 真实播放开始后记录（claude.md §30：playCount + 1、更新 lastPlayed、写入历史）
  Future<void> recordPlayback(
    int songId, {
    Duration position = Duration.zero,
  }) async {
    final now = DateTime.now();
    await _db.customUpdate(
      'UPDATE songs SET play_count = play_count + 1, last_played = ? WHERE id = ?',
      variables: [Variable(now), Variable(songId)],
    );
    await _db
        .into(_db.playbackHistory)
        .insert(
          PlaybackHistoryCompanion.insert(
            songId: songId,
            playedAt: now,
            positionMs: Value(position.inMilliseconds),
          ),
        );
  }

  // ---------- 歌词（claude.md §13 / §14） ----------

  /// 获取歌曲歌词（已按优先级：本地 > 手动 > 网络；
  /// 内容为空的歌词行直接跳过，保证「本地不可用就回落到网络」）
  Future<Lyric?> getLyrics(int songId) async {
    final rows = await (_db.select(
      _db.lyrics,
    )..where((l) => l.songId.equals(songId))).get();
    rows.sort((a, b) {
      final pr = lyricsSourcePriority(b.source)
          .compareTo(lyricsSourcePriority(a.source));
      if (pr != 0) return pr;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    for (final row in rows) {
      if (row.content.trim().isNotEmpty) return row;
    }
    return rows.firstOrNull;
  }

  /// 保存歌词，遵循优先级（claude.md §13.3）：
  /// 本地文件（source=local）高于网络搜索缓存（source=network）；
  /// 网络搜索缓存高于手动选择（source=manual）。
  Future<void> saveLyrics(
    int songId,
    String content, {
    required String source,
    bool isUserSelected = false,
  }) async {
    final existing =
        await (_db.select(_db.lyrics)
              ..where((l) => l.songId.equals(songId) & l.source.equals(source)))
            .getSingleOrNull();

    if (existing != null) {
      if (existing.content == content &&
          existing.isUserSelected == isUserSelected) {
        return;
      }
    }

    final now = DateTime.now();
    if (existing == null) {
      await _db
          .into(_db.lyrics)
          .insert(
            LyricsCompanion.insert(
              songId: songId,
              source: source,
              content: content,
              createdAt: now,
              updatedAt: now,
              isUserSelected: Value(isUserSelected),
            ),
          );
    } else {
      await (_db.update(
        _db.lyrics,
      )..where((l) => l.songId.equals(songId) & l.source.equals(source))).write(
        LyricsCompanion(
          source: Value(source),
          content: Value(content),
          updatedAt: Value(now),
          isUserSelected: Value(isUserSelected),
        ),
      );
    }
  }

  /// 记录最近一次播放进度，用于“记忆播放位置”恢复。
  Future<void> savePlaybackProgress(int songId, Duration position) async {
    final now = DateTime.now();
    await _db
        .into(_db.playbackHistory)
        .insert(
          PlaybackHistoryCompanion.insert(
            songId: songId,
            playedAt: now,
            positionMs: Value(position.inMilliseconds),
          ),
        );
  }

  /// 读取最近一次记忆的位置。
  Future<Duration?> lastPlaybackPosition(int songId) async {
    final row =
        await (_db.select(_db.playbackHistory)
              ..where(
                (p) =>
                    p.songId.equals(songId) & p.positionMs.isBiggerThanValue(0),
              )
              ..orderBy([(p) => OrderingTerm.desc(p.playedAt)])
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return Duration(milliseconds: row.positionMs);
  }

  // ---------- 歌单（claude.md §10） ----------

  Future<Playlist> createPlaylist(String name) async {
    final now = DateTime.now();
    final id = await _db
        .into(_db.playlists)
        .insert(
          PlaylistsCompanion.insert(name: name, createdAt: now, updatedAt: now),
        );
    return (await (_db.select(
      _db.playlists,
    )..where((p) => p.id.equals(id))).getSingle());
  }

  Future<void> renamePlaylist(int playlistId, String name) async {
    await (_db.update(
      _db.playlists,
    )..where((p) => p.id.equals(playlistId))).write(
      PlaylistsCompanion(name: Value(name), updatedAt: Value(DateTime.now())),
    );
  }

  Future<void> deletePlaylist(int playlistId) async {
    await (_db.delete(
      _db.playlists,
    )..where((p) => p.id.equals(playlistId))).go();
  }

  Future<void> addSongToPlaylist(int playlistId, int songId) async {
    final existing =
        await (_db.select(_db.playlistSongs)..where(
              (ps) =>
                  ps.playlistId.equals(playlistId) & ps.songId.equals(songId),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    final maxOrder =
        await (_db.selectOnly(_db.playlistSongs)
              ..addColumns([_db.playlistSongs.sortOrder.max()])
              ..where(_db.playlistSongs.playlistId.equals(playlistId)))
            .getSingle();
    final nextOrder =
        (maxOrder.read(_db.playlistSongs.sortOrder.max()) ?? -1) + 1;
    await _db
        .into(_db.playlistSongs)
        .insert(
          PlaylistSongsCompanion.insert(
            playlistId: playlistId,
            songId: songId,
            sortOrder: nextOrder,
            addedAt: DateTime.now(),
          ),
        );
    await (_db.update(_db.playlists)..where((p) => p.id.equals(playlistId)))
        .write(PlaylistsCompanion(updatedAt: Value(DateTime.now())));
  }

  Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    await (_db.delete(_db.playlistSongs)..where(
          (ps) => ps.playlistId.equals(playlistId) & ps.songId.equals(songId),
        ))
        .go();
  }

  /// 歌单列表（含歌曲数）
  Future<List<PlaylistWithCount>> playlists() async {
    final rows = await (_db.select(
      _db.playlists,
    )..orderBy([(p) => OrderingTerm.desc(p.updatedAt)])).get();
    final result = <PlaylistWithCount>[];
    for (final pl in rows) {
      final count =
          await (_db.selectOnly(_db.playlistSongs)
                ..addColumns([_db.playlistSongs.id.count()])
                ..where(_db.playlistSongs.playlistId.equals(pl.id)))
              .getSingle();
      result.add(
        PlaylistWithCount(
          playlist: pl,
          songCount: count.read(_db.playlistSongs.id.count()) ?? 0,
        ),
      );
    }
    return result;
  }

  /// 歌单内歌曲（按 sortOrder 排序）
  Future<List<Song>> playlistSongs(int playlistId) async {
    final ids =
        await (_db.select(_db.playlistSongs)
              ..where((ps) => ps.playlistId.equals(playlistId))
              ..orderBy([(ps) => OrderingTerm.asc(ps.sortOrder)]))
            .get();
    if (ids.isEmpty) return const [];
    final songIds = ids.map((e) => e.songId).toList();
    return (_db.select(_db.songs)..where((s) => s.id.isIn(songIds))).get();
  }

  // ---------- 聚合 / 统计 ----------

  Future<List<AlbumGroup>> albums() async {
    // 在 Dart 侧聚合：顺带取每张专辑第一首有封面的路径，
    // 让专辑网格也能展示内嵌/网络封面。
    final songs = await allSongs();
    final groups = <String, List<Song>>{};
    for (final s in songs) {
      groups.putIfAbsent(s.album.isEmpty ? '未知专辑' : s.album, () => []).add(s);
    }
    final result = groups.entries.map((e) {
      final list = e.value;
      final artist = list
          .where((s) => s.artist.isNotEmpty)
          .map((s) => s.artist)
          .firstOrNull;
      final artwork = list
          .map((s) => s.artworkPath)
          .where((p) => p != null && p.isNotEmpty)
          .firstOrNull;
      return AlbumGroup(
        name: e.key,
        artist: artist ?? '',
        count: list.length,
        artworkPath: artwork,
      );
    }).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  Future<List<ArtistGroup>> artists() async {
    final artist = _db.songs.artist;
    final rows =
        await (_db.selectOnly(_db.songs)
              ..addColumns([artist, artist.count()])
              ..groupBy([artist])
              ..orderBy([OrderingTerm.asc(artist)]))
            .get();
    return rows
        .map(
          (r) => ArtistGroup(
            name: r.read(artist) ?? '未知歌手',
            count: r.read(artist.count()) ?? 0,
          ),
        )
        .toList();
  }

  Future<LibraryStats> stats() async {
    final song = _db.songs;
    final row =
        await (_db.selectOnly(_db.songs)..addColumns([
              song.id.count(),
              song.album.count(distinct: true),
              song.artist.count(distinct: true),
              song.durationMs.sum(),
              song.fileSize.sum(),
              song.playCount.sum(),
            ]))
            .getSingle();
    final folderCount = await _db.folders.count().getSingle();
    return LibraryStats(
      songCount: row.read(song.id.count()) ?? 0,
      albumCount: row.read(song.album.count(distinct: true)) ?? 0,
      artistCount: row.read(song.artist.count(distinct: true)) ?? 0,
      folderCount: folderCount,
      totalDurationMs: row.read(song.durationMs.sum()) ?? 0,
      totalSize: row.read(song.fileSize.sum()) ?? 0,
      totalPlays: row.read(song.playCount.sum()) ?? 0,
    );
  }

  String _cleanTitle(String? title, String fileName) {
    final t = title?.trim() ?? '';
    if (t.isNotEmpty) return t;
    final base = p.basenameWithoutExtension(fileName).trim();
    return base.isEmpty ? fileName : base;
  }
}
