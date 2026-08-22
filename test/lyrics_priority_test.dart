import 'package:flutter_test/flutter_test.dart';

import 'package:ajax_music/features/lyrics/lyrics_priority.dart';
import 'package:ajax_music/features/lyrics/lyrics_source.dart';

void main() {
  group('Lyrics priority', () {
    test('source priority follows local > manual > network', () {
      expect(
        lyricsSourcePriority('local'),
        greaterThan(lyricsSourcePriority('network')),
      );
      expect(
        lyricsSourcePriority('manual'),
        greaterThan(lyricsSourcePriority('network')),
      );
      expect(
        lyricsSourcePriority('tag'),
        greaterThan(lyricsSourcePriority('network')),
      );
      expect(
        lyricsSourcePriority('manual'),
        greaterThan(lyricsSourcePriority('tag')),
      );
      expect(lyricsSourcePriority('auto'), lyricsSourcePriority('network'));
      expect(
        shouldReplaceLyrics(existingSource: 'manual', newSource: 'network'),
        isFalse,
      );
      expect(
        shouldReplaceLyrics(existingSource: 'network', newSource: 'manual'),
        isTrue,
      );
    });

    test('auto candidate prefers stronger title and synced match', () {
      final best = pickBestAutoCandidate(
        const [
          LyricCandidate(
            title: 'Other Song',
            artist: 'Other Artist',
            content: '[00:01.00]x',
            source: 'LRCLIB',
            synced: true,
          ),
          LyricCandidate(
            title: '晴天',
            artist: '周杰伦',
            content: '[00:01.00]a',
            duration: 210,
            source: 'LRCLIB',
            synced: true,
          ),
          LyricCandidate(
            title: '晴天',
            artist: '周杰伦',
            content: 'plain lyrics',
            duration: 210,
            source: 'lyrics.ovh',
            synced: false,
          ),
        ],
        title: '晴天',
        artist: '周杰伦',
        durationSeconds: 212,
      );

      expect(best, isNotNull);
      expect(best!.artist, '周杰伦');
      expect(best.synced, isTrue);
    });
  });
}
