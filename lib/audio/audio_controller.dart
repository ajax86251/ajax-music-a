import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/data_providers.dart';
import '../features/library/library_controller.dart';
import '../features/lyrics/lyrics_controller.dart';
import '../features/settings/settings_controller.dart';
import 'audio_handler.dart';
import 'audio_state.dart';

/// 全局 AudioHandler 实例（在 main 中初始化后 override）
final audioHandlerProvider = Provider<AppAudioHandler>(
  (ref) => throw UnimplementedError('audioHandlerProvider 必须在 main 中 override'),
);

/// 播放器状态控制器：UI 与 AudioPlayer 之间的唯一桥梁（claude.md §34 / §35）
final playerControllerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);

class PlayerController extends Notifier<PlayerState> {
  AppAudioHandler get _handler => ref.read(audioHandlerProvider);
  final _random = Random();
  int _completionHandledIndex = -1;

  @override
  PlayerState build() {
    // 与底层播放状态同步（仅同步稳定字段：index / playing）
    final sub = _handler.playbackStateStream.listen((ps) {
      final idx = ps.queueIndex;
      // 加载/缓冲期间的短暂 playing=false 是瞬时状态，不翻转 UI
      // （避免从列表点歌进入播放页时唱臂先落后抬的闪动）
      final transient =
          ps.processingState == AudioProcessingState.loading ||
          ps.processingState == AudioProcessingState.buffering;
      final effectivePlaying = (!ps.playing && transient)
          ? state.playing
          : ps.playing;
      final validIndex =
          state.queue.isNotEmpty &&
          idx != null &&
          idx >= 0 &&
          idx < state.queue.length;
      if (validIndex && idx != state.index) {
        state = state.copyWith(index: idx);
      }
      if (effectivePlaying != state.playing) {
        state = state.copyWith(playing: effectivePlaying);
      }
      if (ps.processingState == AudioProcessingState.completed &&
          idx != null &&
          idx == state.index &&
          _completionHandledIndex != idx) {
        _completionHandledIndex = idx;
        unawaited(_advanceAfterCompletion());
      }
    });
    ref.onDispose(sub.cancel);
    // 音效预设：设置恢复完成或用户切换时应用到均衡器（Android）
    ref.listen<SettingsState>(settingsControllerProvider, (prev, next) {
      if (prev?.eqPreset != next.eqPreset) {
        unawaited(_handler.applyEqPreset(next.eqPreset));
      }
    });
    return PlayerState.empty;
  }

  /// 以指定列表作为队列开始播放（列表页点歌入口）
  Future<void> playQueue(List<PlayableItem> items, {int startIndex = 0}) async {
    if (items.isEmpty) return;
    final targetIndex = startIndex.clamp(0, items.length - 1);
    await _savePosition();
    // 先置为播放中：进入播放页的第一帧即与播放状态一致（唱臂贴盘），
    // 异步加载期间的瞬时 false 由 playbackStateStream 的 transient 过滤忽略
    state = state.copyWith(queue: items, index: targetIndex, playing: true);
    await _handler.setQueue(items, startIndex: targetIndex);
    await _startIndex(
      targetIndex,
      restorePosition: true,
      fadeTransition: false,
    );
    // 真实开始播放后才计数（claude.md §30）
    await _recordPlayed(state.current);
    _prefetchLyrics();
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    await _savePosition();
    await _startIndex(index, restorePosition: true, fadeTransition: true);
    await _recordPlayed(state.current);
    _prefetchLyrics();
  }

  Future<void> togglePlay() async {
    if (!state.hasCurrent) {
      // 无队列时兜底（正常流程 UI 不会触发）
      return;
    }
    if (state.playing) {
      await pause();
    } else {
      await _handler.uiPlay();
      state = state.copyWith(playing: true);
    }
  }

  Future<void> pause() async {
    if (!state.hasCurrent) return;
    await _savePosition();
    await _handler.uiPause();
    state = state.copyWith(playing: false);
  }

  Future<void> next() async {
    final n = _nextIndex();
    if (n == null) {
      await pause();
      return;
    }
    await _savePosition();
    await _startIndex(n, restorePosition: false, fadeTransition: true);
    await _recordPlayed(state.current);
    _prefetchLyrics();
  }

  Future<void> previous() async {
    final n = _prevIndex();
    if (n == null) return;
    await _savePosition();
    await _startIndex(n, restorePosition: false, fadeTransition: true);
    await _recordPlayed(state.current);
    _prefetchLyrics();
  }

  Future<void> seek(Duration position) async {
    await _handler.seek(position);
  }

  Future<void> toggleShuffle() async {
    final on = !state.shuffle;
    await _handler.setShuffle(on);
    state = state.copyWith(
      shuffle: on,
      repeat: on ? PlaybackRepeat.off : state.repeat,
    );
  }

  Future<void> cycleRepeat() async {
    final next = switch (state.repeat) {
      PlaybackRepeat.all => PlaybackRepeat.one,
      PlaybackRepeat.one => PlaybackRepeat.off,
      PlaybackRepeat.off => PlaybackRepeat.all,
    };
    state = state.copyWith(
      repeat: next,
      shuffle: next != PlaybackRepeat.off ? false : state.shuffle,
    );
  }

  Future<void> clearQueue() async {
    await _savePosition();
    state = state.copyWith(queue: const [], index: -1, playing: false);
    await _handler.clearQueue();
  }

  /// 追加到队列末尾（不打断当前播放）
  Future<void> enqueue(List<PlayableItem> items) async {
    if (items.isEmpty) return;
    await _handler.enqueue(items);
    state = state.copyWith(queue: [...state.queue, ...items]);
  }

  /// 「下一首播放」：插入到当前歌曲之后（不打断播放）
  Future<void> playNext(PlayableItem item) async {
    final q = [...state.queue];
    final existing = q.indexWhere((e) => e.id == item.id);
    var insertAt = state.index + 1;
    if (existing >= 0) {
      q.removeAt(existing);
      if (existing < insertAt) insertAt -= 1;
    }
    await _handler.insertAt(insertAt, item);
    q.insert(insertAt, item);
    state = state.copyWith(queue: q);
  }

  Future<void> removeAt(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    final queue = [...state.queue]..removeAt(index);
    await _handler.removeAt(index);
    var newIndex = state.index;
    if (index < state.index) {
      newIndex -= 1;
    } else if (index == state.index) {
      newIndex = queue.isEmpty ? -1 : newIndex.clamp(0, queue.length - 1);
    }
    state = state.copyWith(
      queue: queue,
      index: newIndex,
      playing: state.playing && queue.isNotEmpty,
    );
  }

  /// 下一首逻辑索引（随机播放时随机选，否则线性；列表循环回绕）
  int? _nextIndex() {
    final q = state.queue;
    if (q.isEmpty) return null;
    if (state.repeat == PlaybackRepeat.one) return state.index;
    if (state.shuffle && q.length > 1) {
      var n = state.index;
      while (n == state.index) {
        n = _random.nextInt(q.length);
      }
      return n;
    }
    final n = state.index + 1;
    if (n < q.length) return n;
    return state.repeat == PlaybackRepeat.all ? 0 : null;
  }

  int? _prevIndex() {
    final q = state.queue;
    if (q.isEmpty) return null;
    final n = state.index - 1;
    if (n >= 0) return n;
    return state.repeat == PlaybackRepeat.all ? q.length - 1 : 0;
  }

  Future<void> _startIndex(
    int index, {
    required bool restorePosition,
    required bool fadeTransition,
  }) async {
    if (index < 0 || index >= state.queue.length) return;
    _completionHandledIndex = -1;
    final wasPlaying = state.playing;
    final oldIndex = state.index;
    final shouldRestore = restorePosition && !(wasPlaying && oldIndex == index);
    final fade =
        ref.read(settingsControllerProvider).fade &&
        fadeTransition &&
        wasPlaying &&
        oldIndex != index;

    state = state.copyWith(index: index, playing: true);
    if (fade) await _handler.fadeTo(0);
    await _handler.playAt(index);

    if (shouldRestore) {
      final saved = await _resumePosition(state.current);
      if (saved > Duration.zero) {
        await _handler.seek(saved);
      }
    }

    if (fade) await _handler.fadeTo(1);
  }

  Future<void> _advanceAfterCompletion() async {
    try {
      await next();
    } catch (_) {
      state = state.copyWith(playing: false);
    }
  }

  Future<Duration> _resumePosition(PlayableItem? item) async {
    if (!ref.read(settingsControllerProvider).rememberPosition ||
        item == null) {
      return Duration.zero;
    }
    final songId = int.tryParse(item.id);
    if (songId == null || songId <= 0) return Duration.zero;
    final position = await ref
        .read(libraryRepositoryProvider)
        .lastPlaybackPosition(songId);
    if (position == null || position <= Duration.zero) return Duration.zero;
    if (item.duration > Duration.zero &&
        position >= item.duration - const Duration(seconds: 2)) {
      return Duration.zero;
    }
    return position;
  }

  Future<void> _savePosition() async {
    if (!ref.read(settingsControllerProvider).rememberPosition) return;
    final item = state.current;
    final songId = int.tryParse(item?.id ?? '');
    if (songId == null || songId <= 0) return;
    final position = _handler.position;
    if (position <= Duration.zero) return;
    await ref
        .read(libraryRepositoryProvider)
        .savePlaybackProgress(songId, position);
  }

  /// 播放计数与最近播放记录（claude.md §30：真实开始播放后写入）
  Future<void> _recordPlayed(PlayableItem? item) async {
    if (item == null) return;
    final songId = int.tryParse(item.id);
    if (songId == null || songId <= 0) return; // 非音乐库条目
    try {
      await ref.read(libraryRepositoryProvider).recordPlayback(songId);
      // 等待最新查询完成，避免首次启动时已在进行中的空查询覆盖这次记录。
      ref.invalidate(recentProvider);
      await ref.read(recentProvider.future);
      ref.invalidate(libraryStatsProvider);
    } catch (_) {
      // 播放记录失败不影响播放本身；下次播放仍可再次尝试记录。
    }
  }

  /// 后台预取接下来几首歌的歌词（参考 Windows 版：播放时静默预取，
  /// 已有歌词或关闭自动搜索时由 LyricsActions.prefetch 自行跳过）
  void _prefetchLyrics() {
    final q = state.queue;
    final nextStart = state.index + 1;
    if (nextStart >= q.length) return;
    final next = q.sublist(nextStart, min(nextStart + 3, q.length));
    unawaited(ref.read(lyricsActionsProvider).prefetch(next));
  }
}
