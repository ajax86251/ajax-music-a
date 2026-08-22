import 'package:flutter/services.dart';

/// 扫描到的单个音频文件（含原生 MediaMetadataRetriever 读取的元数据）
class ScannedAudio {
  const ScannedAudio({
    required this.uri,
    required this.name,
    required this.size,
    required this.lastModified,
    this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.genre,
    this.trackNumber = 0,
    this.discNumber = 0,
    this.durationMs = 0,
    this.artwork,
    this.lrcUri,
    this.embeddedLyrics,
    this.metadataError,
  });

  final String uri;
  final String name;
  final int size;
  final int lastModified;
  final String? title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final String? genre;
  final int trackNumber;
  final int discNumber;
  final int durationMs;
  final Uint8List? artwork;

  /// 同目录同名 .lrc 边车文件 URI（claude.md §13.3）
  final String? lrcUri;

  /// 尽力提取的内嵌歌词文本（MP3 USLT / ID3v1 / FLAC LYRICS，可能为 null）
  final String? embeddedLyrics;

  /// 原生扫描时的元数据读取异常（用于表层提示）
  final String? metadataError;

  factory ScannedAudio.fromMap(Map<dynamic, dynamic> m) => ScannedAudio(
    uri: m['uri'] as String,
    name: m['name'] as String,
    size: (m['size'] as num).toInt(),
    lastModified: (m['lastModified'] as num).toInt(),
    title: m['title'] as String?,
    artist: m['artist'] as String?,
    album: m['album'] as String?,
    albumArtist: m['albumArtist'] as String?,
    genre: m['genre'] as String?,
    trackNumber: (m['trackNumber'] as num?)?.toInt() ?? 0,
    discNumber: (m['discNumber'] as num?)?.toInt() ?? 0,
    durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
    artwork: m['artwork'] as Uint8List?,
    lrcUri: m['lrcUri'] as String?,
    embeddedLyrics: m['embeddedLyrics'] as String?,
    metadataError: m['metadataError'] as String?,
  );
}

/// SAF 桥接封装（claude.md §3.1 / §3.4 / §4）
///
/// 原生实现位于 MainActivity.kt，通过 MethodChannel 通信。
class SafService {
  SafService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.ajax.music/saf');

  final MethodChannel _channel;

  /// 打开系统文件夹选择器；用户取消返回 null
  Future<({String uri, String name})?> pickMusicFolder() async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'pickMusicFolder',
    );
    if (result == null) return null;
    return (uri: result['uri'] as String, name: result['name'] as String);
  }

  /// 递归扫描所选目录（深度上限 6），返回音频文件与元数据
  Future<List<ScannedAudio>> scanFolder(String treeUri) async {
    final result = await _channel.invokeListMethod<Map<dynamic, dynamic>>(
      'scanFolder',
      {'uri': treeUri},
    );
    if (result == null) return const [];
    return result.map(ScannedAudio.fromMap).toList();
  }

  /// 校验持久化读取权限是否仍然有效
  Future<bool> hasPermission(String treeUri) async {
    return await _channel.invokeMethod<bool>('hasPermission', {
          'uri': treeUri,
        }) ??
        false;
  }

  /// 读取文本文件内容（如边车 .lrc，超限返回 null）
  Future<String?> readTextFile(String uri) async {
    return await _channel.invokeMethod<String>('readTextFile', {'uri': uri});
  }

  /// 释放权限（移除文件夹时调用）
  Future<void> releasePermission(String treeUri) async {
    await _channel.invokeMethod<void>('releasePermission', {'uri': treeUri});
  }
}
