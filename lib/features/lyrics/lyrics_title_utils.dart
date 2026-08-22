/// 标题 / 歌手拆分工具（参考 Windows 版 cleanTitle / titleCandidates）。
///
/// 很多音乐文件的标题是「歌名-歌手」组合（如 "月半小夜曲-李克勤"），
/// 直接拿去搜歌词往往失败；这里负责把真实歌名和歌手拆出来。
library;

/// 去掉文件名开头的编号（"52." "01 - " 等）
String cleanTitle(String value) {
  return value
      .trim()
      .replaceFirst(RegExp(r'^\d{1,3}\s*[.、\-–—]\s*'), '')
      .trim();
}

/// 从可能混入歌手名的标题中拆出真实歌名与歌手：
/// "月半小夜曲-李克勤" → (月半小夜曲, 李克勤)；无分隔符时原样返回
({String title, String? artist}) splitTitleAndArtist(String title) {
  final cleaned = cleanTitle(title);
  final segs = _segments(cleaned);
  if (segs.isEmpty) return (title: cleaned, artist: null);
  if (segs.length >= 2) return (title: segs[0], artist: segs[1]);
  return (title: segs[0], artist: null);
}

/// 标题候选（全名 + 各分段，最多 3 个），供「歌手缺失时纯歌名 + 时长」兜底
List<String> titleOnlyCandidates(String title) {
  final cleaned = cleanTitle(title);
  final segs = _segments(cleaned);
  return [...{cleaned, ...segs}].take(3).toList();
}

/// 歌手字段为空或不可信（"未知歌手 / unknown artist" 等）时视为缺失
bool isUnknownArtist(String artist) {
  final a = artist.trim().toLowerCase();
  return a.isEmpty ||
      a == '未知歌手' ||
      a == '未知艺术家' ||
      a == 'unknown' ||
      a == 'unknown artist' ||
      a == '佚名';
}

/// 按常见分隔符拆段（中英文连字符、间隔号、竖线、波浪线、顿号、逗号）
List<String> _segments(String value) {
  return value
      .split(RegExp(r'[-–—·|~、，,]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty && s.length >= 2)
      .toList();
}
