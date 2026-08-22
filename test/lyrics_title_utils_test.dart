import 'package:flutter_test/flutter_test.dart';

import 'package:ajax_music/features/lyrics/lyrics_title_utils.dart';

void main() {
  group('cleanTitle', () {
    test('去掉开头编号', () {
      expect(cleanTitle('01 - 晴天'), '晴天');
      expect(cleanTitle('52. 月半小夜曲'), '月半小夜曲');
      expect(cleanTitle('12、稻香'), '稻香');
      expect(cleanTitle('晴天'), '晴天');
    });
  });

  group('splitTitleAndArtist', () {
    test('无空格分隔的「歌名-歌手」', () {
      final r = splitTitleAndArtist('月半小夜曲-李克勤');
      expect(r.title, '月半小夜曲');
      expect(r.artist, '李克勤');
    });

    test('带空格分隔的「歌名 - 歌手」', () {
      final r = splitTitleAndArtist('晴天 - 周杰伦');
      expect(r.title, '晴天');
      expect(r.artist, '周杰伦');
    });

    test('英文歌名', () {
      final r = splitTitleAndArtist('Shape of You - Ed Sheeran');
      expect(r.title, 'Shape of You');
      expect(r.artist, 'Ed Sheeran');
    });

    test('无分隔符时原样返回', () {
      final r = splitTitleAndArtist('稻香');
      expect(r.title, '稻香');
      expect(r.artist, isNull);
    });
  });

  group('titleOnlyCandidates', () {
    test('全名 + 各分段，最多 3 个', () {
      final c = titleOnlyCandidates('01. 月半小夜曲-李克勤');
      expect(c.length, lessThanOrEqualTo(3));
      expect(c.first, '月半小夜曲-李克勤');
      expect(c, containsAll(['月半小夜曲', '李克勤']));
    });

    test('无分隔符时只有全名', () {
      expect(titleOnlyCandidates('稻香'), ['稻香']);
    });
  });

  group('isUnknownArtist', () {
    test('空/未知歌手视为缺失', () {
      expect(isUnknownArtist(''), isTrue);
      expect(isUnknownArtist('未知歌手'), isTrue);
      expect(isUnknownArtist('Unknown Artist'), isTrue);
    });

    test('真实歌手名不是缺失', () {
      expect(isUnknownArtist('周杰伦'), isFalse);
    });
  });
}
