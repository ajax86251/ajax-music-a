// LRC 解析器单元测试（claude.md §44）
import 'package:flutter_test/flutter_test.dart';

import 'package:ajax_music/features/lyrics/lrc_parser.dart';

void main() {
  group('LrcParser', () {
    test('解析基础时间标签', () {
      const lrc = '[00:01.00]第一句\n[00:05.50]第二句\n[01:02.25]第三句';
      final doc = LrcParser.parse(lrc);
      expect(doc.lines.length, 3);
      expect(doc.lines[0].text, '第一句');
      expect(doc.lines[0].timestamp, const Duration(seconds: 1));
      expect(doc.lines[1].timestamp, const Duration(milliseconds: 5500));
      expect(
        doc.lines[2].timestamp,
        const Duration(minutes: 1, seconds: 2, milliseconds: 250),
      );
    });

    test('一行多时间标签展开为多句', () {
      const lrc = '[00:10.00][00:20.00]重复句';
      final doc = LrcParser.parse(lrc);
      expect(doc.lines.length, 2);
      expect(doc.lines[0].timestamp, const Duration(seconds: 10));
      expect(doc.lines[1].timestamp, const Duration(seconds: 20));
      expect(doc.lines[1].text, '重复句');
    });

    test('毫秒三位小数与十分位', () {
      const lrc = '[00:00.123]毫秒\n[00:01.5]十分位';
      final doc = LrcParser.parse(lrc);
      expect(doc.lines[0].timestamp, const Duration(milliseconds: 123));
      expect(doc.lines[1].timestamp, const Duration(milliseconds: 1500));
    });

    test('offset 整体偏移', () {
      const lrc = '[offset:+500]\n[00:01.00]偏移后';
      final doc = LrcParser.parse(lrc);
      expect(doc.lines[0].timestamp, const Duration(milliseconds: 1500));
    });

    test('元数据标签被忽略', () {
      const lrc = '[ti:晴天]\n[ar:周杰伦]\n[al:叶惠美]\n[00:01.00]歌词';
      final doc = LrcParser.parse(lrc);
      expect(doc.lines.length, 1);
      expect(doc.lines[0].text, '歌词');
    });

    test('空内容返回空文档', () {
      final doc = LrcParser.parse('   \n');
      expect(doc.isEmpty, isTrue);
    });

    test('indexAt 返回当前行下标', () {
      const lrc = '[00:01.00]a\n[00:05.00]b\n[00:09.00]c';
      final doc = LrcParser.parse(lrc);
      expect(doc.indexAt(Duration.zero), -1);
      expect(doc.indexAt(const Duration(seconds: 3)), 0);
      expect(doc.indexAt(const Duration(seconds: 5)), 1);
      expect(doc.indexAt(const Duration(seconds: 99)), 2);
    });

    test('纯文本歌词按时长均分时间轴', () {
      final doc = LrcParser.parse('第一句\n第二句\n第三句\n第四句');
      expect(doc.synced, isFalse);
      final timed = distributePlainText(
        doc,
        const Duration(seconds: 40),
      );
      expect(timed.lines.length, 4);
      expect(timed.lines[0].timestamp, Duration.zero);
      expect(timed.lines[1].timestamp, const Duration(seconds: 10));
      expect(timed.lines[3].timestamp, const Duration(seconds: 30));
      expect(timed.lines.map((l) => l.text), contains('第二句'));
    });

    test('已同步歌词不会被均分覆盖', () {
      const lrc = '[00:01.00]a\n[00:05.00]b';
      final doc = LrcParser.parse(lrc);
      final timed = distributePlainText(doc, const Duration(seconds: 60));
      expect(timed, same(doc));
    });
  });
}
