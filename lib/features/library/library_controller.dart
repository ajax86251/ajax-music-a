import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/saf_service.dart';
import '../../audio/audio_controller.dart';
import '../../data/data_providers.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/library_repository.dart';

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

  Future<({Folder? folder, ScanSummary? summary})> addFolder() async {
    final picked = await SafService().pickMusicFolder();
    if (picked == null) {
      return (folder: null, summary: null); // 用户取消
    }
    final repo = _ref.read(libraryRepositoryProvider);
    final folder = await repo.addFolder(picked.uri, picked.name);
    final summary = await repo.scanFolder(folder.id);
    _refresh();
    return (folder: folder, summary: summary);
  }

  Future<ScanSummary> rescanFolder(int folderId) async {
    final summary = await _ref
        .read(libraryRepositoryProvider)
        .scanFolder(folderId);
    _refresh();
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
