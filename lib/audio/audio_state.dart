import 'package:audio_service/audio_service.dart';

/// 可播放条目（Phase 2 由 Song 模型转换而来；对应 claude.md §26 Song）
class PlayableItem {
  const PlayableItem({
    required this.id,
    required this.title,
    required this.uri,
    this.artist = '',
    this.album = '',
    this.duration = Duration.zero,
    this.artworkPath,
    this.isFavorite = false,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final String uri; // 本地文件路径或 content:// URI
  final String? artworkPath; // 本地 artwork 文件路径（可为空，用占位图）
  final bool isFavorite;

  PlayableItem copyWith({
    String? title,
    String? artist,
    String? album,
    Duration? duration,
    String? uri,
    String? artworkPath,
    bool? isFavorite,
  }) {
    return PlayableItem(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      uri: uri ?? this.uri,
      artworkPath: artworkPath ?? this.artworkPath,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  /// 转系统媒体条目（通知栏 / 锁屏展示）
  MediaItem toMediaItem() => MediaItem(
    id: uri,
    title: title,
    artist: artist,
    album: album,
    duration: duration,
    artUri: artworkPath != null ? Uri.file(artworkPath!) : null,
  );
}

/// 循环模式（claude.md §19：单曲循环 / 列表循环 / 随机播放）
enum PlaybackRepeat { all, one, off }

/// 播放器状态（稳定字段；position 走独立流，避免高频 rebuild，见 claude.md §33）
class PlayerState {
  const PlayerState({
    this.queue = const [],
    this.index = -1,
    this.playing = false,
    this.shuffle = false,
    this.repeat = PlaybackRepeat.all,
  });

  final List<PlayableItem> queue;
  final int index;
  final bool playing;
  final bool shuffle;
  final PlaybackRepeat repeat;

  bool get hasCurrent => index >= 0 && index < queue.length;

  PlayableItem? get current =>
      (index >= 0 && index < queue.length) ? queue[index] : null;

  PlayerState copyWith({
    List<PlayableItem>? queue,
    int? index,
    bool? playing,
    bool? shuffle,
    PlaybackRepeat? repeat,
  }) {
    return PlayerState(
      queue: queue ?? this.queue,
      index: index ?? this.index,
      playing: playing ?? this.playing,
      shuffle: shuffle ?? this.shuffle,
      repeat: repeat ?? this.repeat,
    );
  }

  static const empty = PlayerState();
}
