import 'dart:math' as math;

import 'lrc_parser.dart';

/// 占位歌词语料（参考 Windows 版 buildFallbackLyrics，纯展示用）
const _pool = [
  '霓虹在风里 轻轻摇晃',
  '把心事折成 一封信纸',
  '这座城市 还没有睡醒',
  '旋律绕过 耳边的晚风',
  '你说月光 会记得今晚',
  '呼吸落进 温热的咖啡',
  '星星藏进 未寄的信',
  '往事在唱 旧时的歌',
  '把今天 装进口袋',
  '远处的灯 一盏盏亮起',
  '时间在走 我们都在',
  '让节奏 慢慢漫过街角',
];

/// 没有真实歌词时的占位歌词：按歌曲时长均分生成带时间轴的行，
/// 保证歌词面板始终有内容可展示、可逐句滚动（参考 Windows 版逻辑）。
List<LyricLine> buildFallbackLyricLines({
  required String title,
  required String artist,
  required String album,
  required int durationMs,
  required int seed,
}) {
  final dur = durationMs > 0 ? durationMs : 200000;
  final n = math.min(18, math.max(10, dur ~/ 4500));
  final gap = dur / n;
  return List.generate(n, (i) {
    final text = i == 0
        ? '《$title》${artist.isEmpty ? '' : ' $artist'} — 来自专辑《${album.isEmpty ? '未知专辑' : album}》'
        : _pool[(i * 7 + seed * 3) % _pool.length];
    return LyricLine(
      timestamp: Duration(milliseconds: (i * gap).round()),
      text: text,
    );
  });
}
