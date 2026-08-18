/// 通用格式化工具
abstract final class Formatters {
  /// 秒 → mm:ss
  static String duration(Duration d) {
    final total = d.inSeconds.clamp(0, 1 << 31);
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  /// 秒 → "x 小时 y 分钟"
  static String totalDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '$h 小时 $m 分钟' : '$m 分钟';
  }

  /// 字节 → 可读大小
  static String bytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var v = bytes.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
  }

  /// 取字符串首字符（用于封面占位）
  static String firstChar(String s) {
    final t = s.trim().replaceFirst(RegExp(r'^[《「(（\[【]+'), '');
    return t.isEmpty ? '♪' : String.fromCharCodes(t.runes.take(1));
  }
}
