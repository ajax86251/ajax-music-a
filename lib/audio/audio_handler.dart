import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/settings/eq_presets.dart';
import 'audio_state.dart';

/// 全局唯一的音频处理中心（claude.md §20 / §35）
///
/// - 独立于 UI 生命周期，负责队列、播放控制、系统媒体中心对接；
/// - UI 不直接接触 AudioPlayer，一律通过 [audioHandlerProvider] 访问。
class AppAudioHandler extends BaseAudioHandler with SeekHandler {
  AppAudioHandler({AudioPlayer? player}) : this._init(player, _createEffects());

  AppAudioHandler._init(AudioPlayer? player, List<AndroidAudioEffect> effects)
      : _equalizer = effects.isEmpty ? null : effects.first as AndroidEqualizer,
        _player = player ??
            AudioPlayer(
              audioPipeline: AudioPipeline(androidAudioEffects: effects),
            ) {
    _player.playbackEventStream.map(_transformEvent).pipe(playbackState);
    // 曲目切换 → 发布媒体信息（通知栏 / 锁屏 / 蓝牙显示，claude.md §21）
    _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _items.length) {
        mediaItem.add(_items[index]);
      }
    });
  }

  /// 均衡器效果实例（仅 Android 创建，iOS/Windows 为 null）
  final AndroidEqualizer? _equalizer;

  final AudioPlayer _player;

  static List<AndroidAudioEffect> _createEffects() =>
      [if (Platform.isAndroid) AndroidEqualizer()];

  /// 当前队列（MediaItem 形态，同步给系统媒体中心）
  final List<MediaItem> _items = [];

  /// UI 可订阅的播放状态流（不含高频 position）
  Stream<PlaybackState> get playbackStateStream => playbackState;

  /// 播放进度流（仅需要进度的 Widget 订阅，见 claude.md §33）
  Stream<Duration> get positionStream => _player.positionStream;

  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;

  Duration get position => _player.position;

  bool get playing => _player.playing;

  /// 初始化音频会话（audio_service 之外的环境使用）
  Future<void> initAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(AudioSessionConfiguration.music());
  }

  Future<void> setShuffle(bool enabled) async {
    // 随机播放由队列控制器在逻辑层实现（见 audio_controller），
    // 这里关闭 just_audio 自带的 shuffle 以避免索引错位。
    await _player.setShuffleModeEnabled(false);
  }

  /// 设置整个队列（可选指定起始曲目）
  Future<void> setQueue(List<PlayableItem> items, {int startIndex = 0}) async {
    _items
      ..clear()
      ..addAll(items.map((e) => e.toMediaItem()));
    queue.add(List.of(_items));

    if (items.isEmpty) {
      await _player.clearAudioSources();
      return;
    }
    final clamped = startIndex.clamp(0, items.length - 1);
    try {
      await _player.setAudioSources(
        items.map(_audioSourceFor).toList(),
        initialIndex: clamped,
        preload: false,
      );
    } catch (_) {
      // 本地文件可能已失效：仅更新状态，不崩溃（claude.md §32）
    }
  }

  /// 在指定索引处播放（随机播放时由控制器传入目标索引）
  Future<void> playAt(int index) async {
    if (index < 0 || index >= _items.length) return;
    if (_player.processingState == ProcessingState.idle) {
      // 新队列通过 setAudioSources(preload:false) 设置后尚未加载，
      // 目标索引已经记录在 just_audio 的待加载请求里：直接 play() 会按该索引加载。
      // 此时绝不能先 seek(index)：just_audio 的 seek() 会清空待加载的初始索引，
      // 随后 play() 会回落到第一首（首次从列表点歌必现「始终播放第一首」的 bug）。
      await _player.play();
    } else {
      await _player.seek(Duration.zero, index: index);
      await _player.play();
    }
  }

  Future<void> setVolume(double value) =>
      _player.setVolume(value.clamp(0.0, 1.0));

  /// 应用均衡器预设（人声增强 / 流行 / 古典 等，参考 Windows 版 eqPresets）。
  /// 仅 Android 生效；参数就绪前调用会等待首次加载后自动应用。
  Future<void> applyEqPreset(int presetIndex) async {
    final eq = _equalizer;
    if (eq == null) return;
    final preset = eqPresets[presetIndex.clamp(0, eqPresets.length - 1)];
    try {
      final params = await eq.parameters;
      final bands = [...params.bands]
        ..sort((a, b) => a.centerFrequency.compareTo(b.centerFrequency));
      for (var i = 0; i < preset.gains.length && i < eqBandCenters.length; i++) {
        final band = _nearestBand(bands, eqBandCenters[i]);
        if (band != null) await band.setGain(preset.gains[i]);
      }
      final enabled = preset.gains.any((g) => g != 0);
      if (enabled != eq.enabled) await eq.setEnabled(enabled);
    } catch (_) {
      // 设备/平台不支持均衡器时静默降级，绝不影响播放
    }
  }

  AndroidEqualizerBand? _nearestBand(
    List<AndroidEqualizerBand> bands,
    double target,
  ) {
    AndroidEqualizerBand? best;
    var bestDiff = double.infinity;
    for (final b in bands) {
      final diff = (b.centerFrequency - target).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = b;
      }
    }
    return best;
  }

  Future<void> uiPlay() => _player.play();

  Future<void> uiPause() => _player.pause();

  Future<void> uiSeek(Duration position) => _player.seek(position);

  Future<void> uiSkipToNext() => _player.seekToNext();

  Future<void> uiSkipToPrevious() => _player.seekToPrevious();

  Future<void> fadeTo(
    double target, {
    Duration duration = const Duration(milliseconds: 220),
  }) async {
    final start = _player.volume;
    final end = target.clamp(0.0, 1.0);
    if ((start - end).abs() < 0.01) return;
    const steps = 8;
    final stepDelay = Duration(
      milliseconds: (duration.inMilliseconds / steps).round(),
    );
    for (var i = 1; i <= steps; i++) {
      final value = start + (end - start) * (i / steps);
      await _player.setVolume(value);
      await Future<void>.delayed(stepDelay);
    }
  }

  /// 追加到队列末尾
  Future<void> enqueue(List<PlayableItem> items) async {
    if (items.isEmpty) return;
    _items.addAll(items.map((e) => e.toMediaItem()));
    queue.add(List.of(_items));
    await _player.addAudioSources(items.map(_audioSourceFor).toList());
  }

  /// 插入到指定索引（「下一首播放」使用，不打断当前播放）
  Future<void> insertAt(int index, PlayableItem item) async {
    final clamped = index.clamp(0, _items.length);
    _items.insert(clamped, item.toMediaItem());
    queue.add(List.of(_items));
    await _player.insertAudioSources(clamped, [_audioSourceFor(item)]);
  }

  /// 移除指定索引
  Future<void> removeAt(int index) async {
    if (index < 0 || index >= _items.length) return;
    _items.removeAt(index);
    queue.add(List.of(_items));
    await _player.removeAudioSourceAt(index);
  }

  Future<void> clearQueue() async {
    _items.clear();
    queue.add(const []);
    await _player.stop();
    await _player.clearAudioSources();
  }

  AudioSource _audioSourceFor(PlayableItem item) {
    // 本地文件：file 路径或 content:// URI 均可被 just_audio 解析
    return AudioSource.uri(Uri.parse(item.uri), tag: item);
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (_player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }

  // ---------- 系统媒体控制（通知栏 / 锁屏 / 蓝牙 / 耳机按键） ----------

  @override
  Future<void> play() async {
    if (await _mediaControlsEnabled()) {
      await uiPlay();
    }
  }

  @override
  Future<void> pause() async {
    if (await _mediaControlsEnabled()) {
      await uiPause();
    }
  }

  @override
  Future<void> seek(Duration position) => uiSeek(position);

  @override
  Future<void> skipToNext() async {
    if (await _mediaControlsEnabled()) {
      await uiSkipToNext();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (await _mediaControlsEnabled()) {
      await uiSkipToPrevious();
    }
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  Future<bool> _mediaControlsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('settings.earphoneControl') ?? true;
  }
}
