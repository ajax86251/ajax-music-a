import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/cover_art_service.dart';
import '../../core/services/saf_service.dart';
import '../../audio/audio_controller.dart';
import '../../data/data_providers.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/cover_art_cache.dart';

/// 文件夹列表
final foldersProvider = FutureProvider<List<Folder>>(
  (ref) => ref.watch(libraryRepositoryProvider).folders(),
);

/// 全部歌曲
final songsProvider = FutureProvider<List<Song>>(
  (ref) => ref.watch(libraryRepositoryProvider).allSongs(),
);

/// 专辑聚合
final albumsProvider = FutureProvider<List<AlbumGroup>>(
  (ref) => ref.watch(libraryRepositoryProvider).albums(),
);

/// 歌手聚合
final artistsProvider = FutureProvider<List<ArtistGroup>>(
  (ref) => ref.watch(libraryRepositoryProvider).artists(),
);

/// 音乐库统计
final libraryStatsProvider = FutureProvider<LibraryStats>(
  (ref) => ref.watch(libraryRepositoryProvider).stats(),
);

/// 全局搜索（按关键词）
final searchSongsProvider = FutureProvider.family<List<Song>, String>(
  (ref, query) => ref.watch(libraryRepositoryProvider).search(query),
);

/// 专辑内歌曲
final songsByAlbumProvider = FutureProvider.family<List<Song>, String>(
  (ref, album) => ref.watch(libraryRepositoryProvider).songsByAlbum(album),
);

/// 歌手歌曲
final songsByArtistProvider = FutureProvider.family<List<Song>, String>(
  (ref, artist) => ref.watch(libraryRepositoryProvider).songsByArtist(artist),
);

/// 我喜欢的音乐（Phase 3 完整接入，先提供查询）
final favoritesProvider = FutureProvider<List<Song>>(
  (ref) => ref.watch(libraryRepositoryProvider).favorites(),
);

/// 最近播放
final recentProvider = FutureProvider<List<Song>>(
  (ref) => ref.watch(libraryRepositoryProvider).recent(100),
);

/// 歌单列表
final playlistsProvider = FutureProvider<List<PlaylistWithCount>>(
  (ref) => ref.watch(libraryRepositoryProvider).playlists(),
);

/// 歌单内歌曲
final playlistSongsProvider = FutureProvider.family<List<Song>, int>(
  (ref, playlistId) =>
      ref.watch(libraryRepositoryProvider).playlistSongs(playlistId),
);

/// 音乐库操作（添加/扫描/移除文件夹等），完成后刷新相关数据
class LibraryActions {
  LibraryActions(this._ref);

  final Ref _ref;
  bool _coverFetchRunning = false;

  Future<({Folder? folder, ScanSummary? summary})> addFolder() async {
    final picked = await SafService().pickMusicFolder();
    if (picked == null) {
      return (folder: null, summary: null); // 用户取消
    }
    final repo = _ref.read(libraryRepositoryProvider);
    final folder = await repo.addFolder(picked.uri, picked.name);
    final summary = await repo.scanFolder(folder.id);
    _refresh();
    unawaited(fetchMissingCovers());
    return (folder: folder, summary: summary);
  }

  Future<ScanSummary> rescanFolder(int folderId) async {
    final summary = await _ref
        .read(libraryRepositoryProvider)
        .scanFolder(folderId);
    _refresh();
    unawaited(fetchMissingCovers());
    return summary;
  }

  Future<void> removeFolder(int folderId) async {
    await _ref.read(libraryRepositoryProvider).removeFolder(folderId);
    await _ref.read(playerControllerProvider.notifier).clearQueue();
    _refresh();
  }

  Future<void> setFavorite(int songId, bool value) async {
    await _ref.read(libraryRepositoryProvider).setFavorite(songId, value);
    _refresh();
  }

  // ---------- 歌单操作 ----------

  Future<Playlist> createPlaylist(String name) async {
    final pl = await _ref.read(libraryRepositoryProvider).createPlaylist(name);
    _refresh();
    return pl;
  }

  Future<void> renamePlaylist(int playlistId, String name) async {
    await _ref.read(libraryRepositoryProvider).renamePlaylist(playlistId, name);
    _refresh();
  }

  Future<void> deletePlaylist(int playlistId) async {
    await _ref.read(libraryRepositoryProvider).deletePlaylist(playlistId);
    _refresh();
  }

  Future<void> addSongToPlaylist(int playlistId, int songId) async {
    await _ref
        .read(libraryRepositoryProvider)
        .addSongToPlaylist(playlistId, songId);
    _refresh();
  }

  Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    await _ref
        .read(libraryRepositoryProvider)
        .removeSongFromPlaylist(playlistId, songId);
    _refresh();
  }

  /// 后台获取缺失封面（内嵌 / 同目录封面都没有时，网络兜底）。
  /// 队列 + 限流 + 缓存优先，失败静默，绝不阻塞扫描、列表显示与播放。
  Future<void> fetchMissingCovers({bool forceRetry = false}) async {
    if (_coverFetchRunning) return;
    _coverFetchRunning = true;
    final repo = _ref.read(libraryRepositoryProvider);
    final service = _ref.read(coverArtServiceProvider);
    final cache = _ref.read(coverArtCacheProvider);
    try {
      final songs = await repo.songsWithoutArtwork();
      if (songs.isEmpty) return;

      final cacheRows = await repo.allCoverCache();
      final cacheByKey = {for (final c in cacheRows) c.cacheKey: c};
      final now = DateTime.now();

      // 按 cache_key 分组（同一首歌 / 移动过的文件共享同一 key），
      // 并应用缓存命中 / "未找到" / "失败" 的重试策略
      final groups = <String, List<Song>>{};
      for (final song in songs) {
        final key = cache.coverCacheKeyFor(song);
        final row = cacheByKey[key];
        if (row == null) {
          groups.putIfAbsent(key, () => []).add(song);
          continue;
        }
        if (row.status == CoverArtStatus.ok) {
          final path = row.filePath;
          if (path != null && File(path).existsSync()) {
            await repo.setSongArtwork(song.id, path);
          } else {
            // 缓存文件丢失：重新获取
            groups.putIfAbsent(key, () => []).add(song);
          }
        } else if (row.status == CoverArtStatus.notFound) {
          if (forceRetry || now.difference(row.updatedAt) > cache.notFoundRetry) {
            groups.putIfAbsent(key, () => []).add(song);
          }
        } else if (row.status == CoverArtStatus.failed) {
          if (forceRetry || now.difference(row.updatedAt) > cache.failedRetry) {
            groups.putIfAbsent(key, () => []).add(song);
          }
        }
      }
      if (groups.isEmpty) return;

      final entries = groups.entries.toList();
      var next = 0;
      var processed = 0;
      Future<void> worker() async {
        while (true) {
          final i = next++;
          if (i >= entries.length) return;
          await _fetchCoverGroup(
            entries[i].key,
            entries[i].value,
            repo: repo,
            service: service,
            cache: cache,
          );
          processed++;
          // 分批刷新 UI，避免每首歌都重建列表
          if (processed % 3 == 0 || processed == entries.length) {
            _refresh();
          }
        }
      }
      await Future.wait([worker(), worker()]);
    } catch (_) {
      // 封面获取是纯兜底，任何异常都不影响现有功能
    } finally {
      _coverFetchRunning = false;
    }
  }

  Future<void> _fetchCoverGroup(
    String key,
    List<Song> songs, {
    required LibraryRepository repo,
    required CoverArtService service,
    required CoverArtCache cache,
  }) async {
    final first = songs.first;
    try {
      final result = await service.fetchCover(
        title: first.title.isEmpty ? first.fileName : first.title,
        artist: first.artist,
        album: first.album.isEmpty ? null : first.album,
        durationMs: first.durationMs,
      );
      if (result == null) {
        await repo.saveCoverCache(
          cacheKey: key,
          status: CoverArtStatus.notFound,
        );
        return;
      }
      final file = await cache.saveCover(key, result.bytes);
      await repo.saveCoverCache(
        cacheKey: key,
        status: CoverArtStatus.ok,
        filePath: file.path,
      );
      for (final s in songs) {
        await repo.setSongArtwork(s.id, file.path);
      }
    } catch (_) {
      await repo.saveCoverCache(cacheKey: key, status: CoverArtStatus.failed);
    }
  }

  void _refresh() {
    _ref.invalidate(foldersProvider);
    _ref.invalidate(songsProvider);
    _ref.invalidate(albumsProvider);
    _ref.invalidate(artistsProvider);
    _ref.invalidate(libraryStatsProvider);
    _ref.invalidate(favoritesProvider);
    _ref.invalidate(recentProvider);
    _ref.invalidate(playlistsProvider);
    _ref.invalidate(playlistSongsProvider);
  }
}

final libraryActionsProvider = Provider<LibraryActions>(
  (ref) => LibraryActions(ref),
);
