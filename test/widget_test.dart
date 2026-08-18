// Phase 1 冒烟测试：纯 Dart 工具函数 + 状态模型（无需平台插件）
import 'package:flutter_test/flutter_test.dart';

import 'package:ajax_music/audio/audio_state.dart';
import 'package:ajax_music/core/utils/formatters.dart';

void main() {
  group('Formatters', () {
    test('duration 输出 mm:ss', () {
      expect(Formatters.duration(const Duration(seconds: 65)), '1:05');
      expect(Formatters.duration(const Duration(seconds: 5)), '0:05');
      expect(Formatters.duration(Duration.zero), '0:00');
    });

    test('totalDuration 输出小时/分钟', () {
      expect(Formatters.totalDuration(const Duration(minutes: 42)), '42 分钟');
      expect(
        Formatters.totalDuration(const Duration(hours: 86, minutes: 42)),
        '86 小时 42 分钟',
      );
    });

    test('bytes 输出可读大小', () {
      expect(Formatters.bytes(0), '0 B');
      expect(Formatters.bytes(1024), '1.0 KB');
      expect(Formatters.bytes(1024 * 1024 * 9), '9.0 MB');
    });

    test('firstChar 去除专辑前缀括号', () {
      expect(Formatters.firstChar('七里香'), '七');
      expect(Formatters.firstChar('(Live)'), 'L');
      expect(Formatters.firstChar(''), '♪');
    });
  });

  group('PlayerState', () {
    test('current 取当前索引条目', () {
      const state = PlayerState(
        queue: [PlayableItem(id: '1', title: 'A', uri: 'file://a')],
        index: 0,
      );
      expect(state.current?.title, 'A');
      expect(state.hasCurrent, isTrue);
    });

    test('空队列 hasCurrent = false', () {
      const state = PlayerState.empty;
      expect(state.hasCurrent, isFalse);
      expect(state.current, isNull);
    });

    test('copyWith 保持其他字段', () {
      const state = PlayerState(shuffle: true);
      final next = state.copyWith(playing: true);
      expect(next.shuffle, isTrue);
      expect(next.playing, isTrue);
    });
  });
}
