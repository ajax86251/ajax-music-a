import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:ajax_music/core/services/cover_art_service.dart';
import 'package:ajax_music/data/repositories/cover_art_cache.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final Future<http.Response> Function(http.Request request) handler;
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    calls++;
    final req = http.Request(request.method, request.url);
    req.headers.addAll(request.headers);
    return handler(req).then(
      (r) => http.StreamedResponse(Stream.value(r.bodyBytes), r.statusCode),
    );
  }
}

RecordingInfo rec({
  String title = '晴天',
  List<String> artists = const ['周杰伦'],
  String? album = '叶惠美',
  int? lengthMs = 269000,
  String? releaseGroupId = 'rg-1',
}) =>
    RecordingInfo(
      title: title,
      artists: artists,
      album: album,
      lengthMs: lengthMs,
      releaseGroupId: releaseGroupId,
    );

void main() {
  group('normalizeCoverText', () {
    test('去括号内容 / feat. / 版本标记 / 大小写', () {
      expect(normalizeCoverText('晴天 (Live)'), '晴天');
      expect(normalizeCoverText('Shape of You - Ed Sheeran'), 'shape of you');
      expect(normalizeCoverText('Song feat. Someone'), 'song');
      expect(normalizeCoverText('歌曲 (Remastered 2021)'), '歌曲');
      expect(
        normalizeCoverText('Hotel California (Live at ...)'),
        'hotel california',
      );
      expect(normalizeCoverText('A-B'), 'a b');
      expect(normalizeCoverText('  多个   空格 '), '多个 空格');
    });
  });

  group('coverCacheKey', () {
    final cache = CoverArtCache();

    test('相同元数据生成相同 key，时长分桶内稳定', () {
      final k1 = cache.coverCacheKey(
        artist: '周杰伦',
        title: '晴天',
        album: '叶惠美',
        durationMs: 269000,
      );
      final k2 = cache.coverCacheKey(
        artist: ' 周杰伦 ',
        title: '晴天 (Live)',
        album: '叶惠美',
        durationMs: 275000,
      );
      expect(k1, k2);
    });

    test('歌手/标题不同则 key 不同', () {
      final a = cache.coverCacheKey(
        artist: '周杰伦',
        title: '晴天',
        album: '叶惠美',
        durationMs: 269000,
      );
      final b = cache.coverCacheKey(
        artist: '林俊杰',
        title: '晴天',
        album: '叶惠美',
        durationMs: 269000,
      );
      expect(a, isNot(b));
    });

    test('时长跨分桶则 key 不同（超长版本）', () {
      final a = cache.coverCacheKey(
        artist: 'x',
        title: 'y',
        album: 'z',
        durationMs: 269000,
      );
      final b = cache.coverCacheKey(
        artist: 'x',
        title: 'y',
        album: 'z',
        durationMs: 600000,
      );
      expect(a, isNot(b));
    });
  });

  group('pickBestCoverMatch', () {
    test('歌手+时长+专辑全部匹配时接受', () {
      final best = pickBestCoverMatch(
        [rec()],
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
        durationMs: 269000,
      );
      expect(best, isNotNull);
      expect(best!.releaseGroupId, 'rg-1');
    });

    test('标题不匹配时拒绝', () {
      final best = pickBestCoverMatch(
        [rec(title: '稻香')],
        title: '晴天',
        artist: '周杰伦',
        durationMs: 269000,
      );
      expect(best, isNull);
    });

    test('歌手不匹配且无时长信息时拒绝（避免配错封面）', () {
      final best = pickBestCoverMatch(
        [rec(artists: ['林俊杰'], lengthMs: null)],
        title: '晴天',
        artist: '周杰伦',
        durationMs: null,
      );
      expect(best, isNull);
    });

    test('歌手缺失但有相近时长时接受', () {
      final best = pickBestCoverMatch(
        [rec(artists: const [], lengthMs: 270000)],
        title: '晴天',
        artist: '',
        album: '叶惠美',
        durationMs: 269000,
      );
      expect(best, isNotNull);
    });

    test('feat. 多艺人：查询歌手包含于候选艺人时接受', () {
      final best = pickBestCoverMatch(
        [rec(artists: ['周杰伦', '蔡依林'])],
        title: '晴天',
        artist: '周杰伦 feat. 蔡依林',
        durationMs: 269000,
      );
      expect(best, isNotNull);
    });

    test('版本差异：Live/Remastered 归一后仍能匹配', () {
      final best = pickBestCoverMatch(
        [rec(title: '晴天 (Live)')],
        title: '晴天',
        artist: '周杰伦',
        durationMs: 269000,
      );
      expect(best, isNotNull);
    });

    test('时长差异过大时拒绝（长现场版）', () {
      final best = pickBestCoverMatch(
        [rec(lengthMs: 600000)],
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
        durationMs: 269000,
      );
      expect(best, isNull);
    });
  });

  group('parseRecordings', () {
    test('解析 MusicBrainz JSON', () {
      final recs = parseRecordings({
        'recordings': [
          {
            'id': 'rec-1',
            'title': '晴天',
            'length': 269000,
            'artist-credit': [
              {'name': '周杰伦'},
            ],
            'releases': [
              {
                'id': 'rel-1',
                'title': '叶惠美',
                'release-group': {'id': 'rg-1', 'title': '叶惠美'},
              },
            ],
          },
        ],
      });
      expect(recs.length, 1);
      expect(recs[0].title, '晴天');
      expect(recs[0].artists, ['周杰伦']);
      expect(recs[0].album, '叶惠美');
      expect(recs[0].lengthMs, 269000);
      expect(recs[0].releaseGroupId, 'rg-1');
      expect(recs[0].releaseId, 'rel-1');
    });
  });

  group('buildMusicBrainzQueries', () {
    test('「歌名-歌手」且歌手字段为空时，用标题拆出的歌手搜索', () {
      final queries = buildMusicBrainzQueries(
        title: '晴天-周杰伦',
        artist: '',
        album: null,
      );
      expect(queries, contains('recording:"晴天" AND artist:"周杰伦"'));
    });

    test('歌手字段是"未知歌手"时，仍用标题拆出的歌手搜索', () {
      final queries = buildMusicBrainzQueries(
        title: '月半小夜曲-李克勤',
        artist: '未知歌手',
        album: null,
      );
      expect(queries, contains('recording:"月半小夜曲" AND artist:"李克勤"'));
    });

    test('歌手可信时直接用歌手字段', () {
      final queries = buildMusicBrainzQueries(
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
      );
      expect(
        queries.first,
        'recording:"晴天" AND artist:"周杰伦" AND release:"叶惠美"',
      );
      // 专辑条件可能误匹配，额外保留无专辑的降级查询
      expect(queries, contains('recording:"晴天" AND artist:"周杰伦"'));
    });

    test('歌手未知且标题无歌手时，退化为纯歌名搜索', () {
      final queries = buildMusicBrainzQueries(
        title: '晴天',
        artist: '未知歌手',
        album: '叶惠美',
      );
      expect(queries, contains('recording:"晴天" AND release:"叶惠美"'));
      expect(queries, contains('recording:"晴天"'));
      expect(queries.any((q) => q.contains('artist:')), isFalse);
    });
  });

  group('iTunes 兜底', () {
    test('解析 iTunes JSON 并把 100px 封面放大到 512px', () {
      final tracks = parseItunesResults({
        'results': [
          {
            'artistName': '周杰伦',
            'trackName': '晴天',
            'collectionName': '叶惠美',
            'trackTimeMillis': 269000,
            'artworkUrl100':
                'https://is1-ssl.mzstatic.com/image/thumb/abc/100x100bb.jpg',
          },
        ],
      });
      expect(tracks.length, 1);
      expect(tracks[0].title, '晴天');
      expect(tracks[0].artist, '周杰伦');
      expect(
        tracks[0].artworkUrl,
        'https://is1-ssl.mzstatic.com/image/thumb/abc/512x512bb.jpg',
      );
    });

    test('iTunes 匹配：歌手+时长+专辑命中', () {
      final best = pickBestItunesMatch(
        [
          ItunesTrack(
            title: '晴天',
            artist: '周杰伦',
            album: '叶惠美',
            lengthMs: 269000,
            artworkUrl: 'https://example.com/600.jpg',
          ),
        ],
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
        durationMs: 269000,
      );
      expect(best, isNotNull);
      expect(best!.artworkUrl, 'https://example.com/600.jpg');
    });

    test('iTunes 匹配：歌手不同且无时长时拒绝', () {
      final best = pickBestItunesMatch(
        [
          ItunesTrack(
            title: '晴天',
            artist: '林俊杰',
            album: '叶惠美',
            artworkUrl: 'https://example.com/600.jpg',
          ),
        ],
        title: '晴天',
        artist: '周杰伦',
        album: '叶惠美',
        durationMs: null,
      );
      expect(best, isNull);
    });

    test('iTunes 匹配：「歌名-歌手」标题可拆分匹配', () {
      final best = pickBestItunesMatch(
        [
          ItunesTrack(
            title: '晴天',
            artist: '周杰伦',
            lengthMs: 269000,
            artworkUrl: 'https://example.com/600.jpg',
          ),
        ],
        title: '晴天-周杰伦',
        artist: '',
        album: null,
        durationMs: 269000,
      );
      expect(best, isNotNull);
    });
  });

  group('MusicBrainz release 兜底（Artist + Album）', () {
    test('解析 release JSON', () {
      final releases = parseReleases({
        'releases': [
          {
            'id': 'rel-1',
            'title': '叶惠美',
            'artist-credit': [
              {'name': '周杰伦'},
            ],
            'release-group': {'id': 'rg-1'},
          },
        ],
      });
      expect(releases.length, 1);
      expect(releases[0].title, '叶惠美');
      expect(releases[0].releaseGroupId, 'rg-1');
      expect(releases[0].releaseId, 'rel-1');
    });

    test('专辑与歌手都匹配时接受', () {
      final best = pickBestReleaseMatch(
        [
          ReleaseInfo(
            title: '叶惠美',
            artists: ['周杰伦'],
            releaseId: 'r1',
            releaseGroupId: 'rg1',
          ),
        ],
        artist: '周杰伦',
        album: '叶惠美',
      );
      expect(best, isNotNull);
      expect(best!.releaseGroupId, 'rg1');
    });

    test('歌手不匹配时拒绝', () {
      final best = pickBestReleaseMatch(
        [
          ReleaseInfo(title: '叶惠美', artists: ['林俊杰'], releaseId: 'r1'),
        ],
        artist: '周杰伦',
        album: '叶惠美',
      );
      expect(best, isNull);
    });

    test('专辑不匹配时拒绝', () {
      final best = pickBestReleaseMatch(
        [
          ReleaseInfo(title: '七里香', artists: ['周杰伦'], releaseId: 'r1'),
        ],
        artist: '周杰伦',
        album: '叶惠美',
      );
      expect(best, isNull);
    });
  });

  group('CoverArtService 请求去重', () {
    test('同一首歌的并发请求复用同一个 Future', () async {
      final gate = Completer<http.Response>();
      final client = _FakeClient((_) => gate.future);
      final service = CoverArtService(client: client);
      final f1 = service.fetchCover(
        title: '晴天',
        artist: '周杰伦',
        durationMs: 269000,
      );
      final f2 = service.fetchCover(
        title: '晴天',
        artist: '周杰伦',
        durationMs: 269000,
      );
      expect(identical(f1, f2), isTrue);

      gate.complete(http.Response('{}', 200));
      final r1 = await f1;
      expect(r1, isNull);
      // 两个源都没有结果时只走了一条请求链（MusicBrainz 1 次 + iTunes 1 次）
      expect(client.calls, 2);
    });

    test('不同歌曲使用不同的 Future', () {
      final service = CoverArtService(client: _FakeClient((_) async {
        return http.Response('{}', 200);
      }));
      final f1 = service.fetchCover(title: '晴天', artist: '周杰伦');
      final f2 = service.fetchCover(title: '稻香', artist: '周杰伦');
      expect(identical(f1, f2), isFalse);
    });
  });
}
