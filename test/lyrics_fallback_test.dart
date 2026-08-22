import 'package:flutter_test/flutter_test.dart';

import 'package:ajax_music/features/lyrics/lyrics_fallback.dart';

void main() {
  group('buildFallbackLyricLines', () {
    test('生成按时长均分的时间轴占位歌词', () {
      final lines = buildFallbackLyricLines(
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
        durationMs: 240000,
        seed: 1,
      );
      expect(lines.length, inInclusiveRange(10, 18));
      expect(lines.first.text, contains('晴天'));
      expect(lines.first.text, contains('周杰伦'));
      // 时间戳递增
      for (var i = 1; i < lines.length; i++) {
        expect(lines[i].timestamp, greaterThan(lines[i - 1].timestamp));
      }
      // 最后一行不超出歌曲时长
      expect(
        lines.last.timestamp,
        lessThanOrEqualTo(const Duration(milliseconds: 240000)),
      );
    });

    test('时长为 0 时使用默认时长', () {
      final lines = buildFallbackLyricLines(
        title: 'x',
        artist: '',
        album: '',
        durationMs: 0,
        seed: 2,
      );
      expect(lines.length, greaterThanOrEqualTo(10));
      expect(lines.last.timestamp.inMilliseconds, greaterThan(0));
    });
  });
}
