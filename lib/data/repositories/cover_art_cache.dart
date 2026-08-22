import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/services/cover_art_service.dart';
import '../database/app_database.dart';

/// 封面缓存状态值
abstract final class CoverArtStatus {
  static const ok = 'ok';
  static const notFound = 'not_found';
  static const failed = 'failed';
}

/// 网络封面本地缓存管理：
/// - 缓存文件独立存放于应用私有目录 cover_art/；
/// - cache_key 由 Artist + Title + Album + 时长分段生成，与文件路径无关，
///   文件移动/重命名不会触发重复下载；
/// - not_found / failed 状态也有缓存与重试窗口，避免每次扫描重复请求。
class CoverArtCache {
  /// 下载失败后的重试窗口
  final Duration failedRetry = const Duration(hours: 24);

  /// "未找到"状态的重试窗口（30 天，或元数据 cache_key 变化时立即重试）
  final Duration notFoundRetry = const Duration(days: 30);

  Future<Directory> _cacheDir() async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'cover_art'),
    );
    await dir.create(recursive: true);
    return dir;
  }

  /// 生成封面缓存 key
  String coverCacheKey({
    required String artist,
    required String title,
    String? album,
    int? durationMs,
  }) {
    // 60 秒分桶：几秒内的时长差异不改变 key，跨版本（长现场版）仍可区分
    final bucket = durationMs != null && durationMs > 0
        ? (durationMs ~/ 1000) ~/ 60
        : 0;
    return [
      normalizeCoverText(artist),
      normalizeCoverText(title),
      normalizeCoverText(album ?? ''),
      bucket,
    ].join('|');
  }

  String coverCacheKeyFor(Song song) => coverCacheKey(
    artist: song.artist,
    title: song.title.isEmpty ? song.fileName : song.title,
    album: song.album.isEmpty ? null : song.album,
    durationMs: song.durationMs,
  );

  String _fileNameFor(String key) =>
      'cover_${key.hashCode.toRadixString(16)}.jpg';

  /// 保存封面字节到本地缓存，返回文件
  Future<File> saveCover(String key, Uint8List bytes) async {
    final dir = await _cacheDir();
    final file = File(p.join(dir.path, _fileNameFor(key)));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}

final coverArtCacheProvider = Provider<CoverArtCache>(
  (ref) => CoverArtCache(),
);
