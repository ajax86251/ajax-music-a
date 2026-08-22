import 'dart:math' as math;

import 'lyrics_source.dart';

int lyricsSourcePriority(String source) => switch (source) {
  'local' => 5,
  'manual' => 4,
  'tag' => 3,
  'LRCLIB' => 2,
  'lyrics.ovh' => 2,
  'network' => 2,
  'auto' => 2,
  _ => 0,
};

bool shouldReplaceLyrics({
  required String existingSource,
  required String newSource,
}) {
  return lyricsSourcePriority(newSource) >=
      lyricsSourcePriority(existingSource);
}

LyricCandidate? pickBestAutoCandidate(
  List<LyricCandidate> candidates, {
  required String title,
  required String artist,
  String? album,
  int? durationSeconds,
}) {
  LyricCandidate? best;
  var bestScore = -1;

  for (final candidate in candidates) {
    final content = candidate.content?.trim();
    if (content == null || content.isEmpty) continue;

    var score = 0;
    score += _stringScore(candidate.title, title, exact: 60, fuzzy: 30);
    score += _stringScore(candidate.artist, artist, exact: 45, fuzzy: 18);
    if (album != null && album.trim().isNotEmpty) {
      score += _stringScore(candidate.album ?? '', album, exact: 14, fuzzy: 6);
    }
    score += candidate.synced ? 16 : 8;

    if (durationSeconds != null &&
        durationSeconds > 0 &&
        candidate.duration != null) {
      final diff = (candidate.duration! - durationSeconds).abs();
      score += math.max(0, 28 - diff * 3);
    } else if (durationSeconds != null && durationSeconds > 0) {
      score += 4;
    }

    score += math.min(8, content.length ~/ 120);

    if (score > bestScore) {
      bestScore = score;
      best = candidate;
    }
  }

  if (best == null) return null;
  if (bestScore < 20 && candidates.length > 1) return null;
  return best;
}

int _stringScore(
  String candidate,
  String expected, {
  required int exact,
  required int fuzzy,
}) {
  final a = _norm(candidate);
  final b = _norm(expected);
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return exact;
  if (a.contains(b) || b.contains(a)) return fuzzy;
  return 0;
}

String _norm(String value) {
  return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
}
