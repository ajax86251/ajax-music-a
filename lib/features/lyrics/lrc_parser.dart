/// 自研 LRC 解析器（claude.md §14：不依赖大型第三方框架）
///
/// 支持：
/// - `[mm:ss.xx]` 时间标签（xx 支持 1~3 位小数）
/// - 一行多个时间标签（重复句）
/// - `[offset:±ms]` 整体偏移
/// - 元数据标签 `[ti:]/[ar:]/[al:]/[by:]/[re:]/[ve:]` 忽略
class LyricLine {
  const LyricLine({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;

  @override
  String toString() =>
      '[${timestamp.inMinutes}:${(timestamp.inSeconds % 60).toString().padLeft(2, '0')}] $text';
}

/// 解析后的歌词文档
class LrcDocument {
  const LrcDocument({
    required this.lines,
    this.raw = '',
    this.source = '',
    this.isUserSelected = false,
    this.synced = true,
  });

  final List<LyricLine> lines;
  final String raw;
  final String source; // manual | local | auto
  final bool isUserSelected;

  /// 是否带时间轴（可逐句高亮/滚动）。纯文本歌词（无 `[mm:ss]` 标签）为 false。
  final bool synced;

  bool get isEmpty => lines.isEmpty;

  /// 当前播放位置对应的歌词行下标（无匹配返回 -1）
  int indexAt(Duration position) {
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (position >= lines[i].timestamp) {
        idx = i;
      } else {
        break;
      }
    }
    return idx;
  }
}

abstract final class LrcParser {
  static final _timeTag = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
  static final _metaTag = RegExp(
    r'^\[(ti|ar|al|by|re|ve|length):',
    caseSensitive: false,
  );

  static LrcDocument parse(
    String content, {
    String source = '',
    bool isUserSelected = false,
  }) {
    final raw = content.trim();
    if (raw.isEmpty) {
      return LrcDocument(
        lines: const [],
        source: source,
        isUserSelected: isUserSelected,
        synced: false,
      );
    }

    var offsetMs = 0;
    final lines = <LyricLine>[];

    for (final rawLine in raw.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // [offset:±ms]
      final offsetMatch = RegExp(r'\[offset:\s*([+-]?\d+)\s*\]')
          .firstMatch(line);
      if (offsetMatch != null) {
        offsetMs = int.tryParse(offsetMatch.group(1) ?? '0') ?? 0;
        continue;
      }
      // 元数据标签
      if (_metaTag.hasMatch(line)) continue;

      final matches = _timeTag.allMatches(line).toList();
      if (matches.isEmpty) continue;

      final text = line.substring(matches.last.end).trim();
      for (final m in matches) {
        final min = int.tryParse(m.group(1) ?? '0') ?? 0;
        final sec = int.tryParse(m.group(2) ?? '0') ?? 0;
        final frac = m.group(3) ?? '0';
        // 1 位 = 十分位 → ×100ms；2 位 = 百分位 → ×10ms；3 位 = 毫秒
        final ms = switch (frac.length) {
          1 => (int.tryParse(frac) ?? 0) * 100,
          2 => (int.tryParse(frac) ?? 0) * 10,
          _ => int.tryParse(frac) ?? 0,
        };
        final ts =
            Duration(minutes: min, seconds: sec, milliseconds: ms) +
            Duration(milliseconds: offsetMs);
        if (ts < Duration.zero) continue;
        lines.add(LyricLine(timestamp: ts, text: text));
      }
    }

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    if (lines.isNotEmpty) {
      return LrcDocument(
        lines: lines,
        raw: raw,
        source: source,
        isUserSelected: isUserSelected,
      );
    }

    // 无任何时间标签 → 纯文本歌词：逐行展示，但不参与时间同步（synced=false）
    final plain = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => LyricLine(timestamp: Duration.zero, text: l))
        .toList();
    return LrcDocument(
      lines: plain,
      raw: raw,
      source: source,
      isUserSelected: isUserSelected,
      synced: false,
    );
  }
}

/// 纯文本歌词按歌曲时长均分时间轴（参考 Windows 版：
/// 网络纯文本歌词没有时间戳，均分后也能逐句高亮/滚动）。
LrcDocument distributePlainText(LrcDocument doc, Duration duration) {
  if (doc.synced || doc.lines.isEmpty) return doc;
  final totalMs =
      duration.inMilliseconds > 0
      ? duration.inMilliseconds
      : const Duration(seconds: 240).inMilliseconds;
  final gap = totalMs / doc.lines.length;
  final lines = doc.lines.asMap().entries.map((e) {
    return LyricLine(
      timestamp: Duration(milliseconds: (e.key * gap).round()),
      text: e.value.text,
    );
  }).toList();
  return LrcDocument(
    lines: lines,
    raw: doc.raw,
    source: doc.source,
    isUserSelected: doc.isUserSelected,
    synced: false,
  );
}
