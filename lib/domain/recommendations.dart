import 'models.dart';

class Recommendation {
  const Recommendation(
    this.tracks, {
    required this.reason,
    required this.fallback,
  });
  final List<MusicTrack> tracks;
  final String reason;
  final bool fallback;
}

List<MusicTrack> recentTracks(Iterable<MusicTrack> values) {
  final result = values.toList()
    ..sort((a, b) {
      final time = b.addedAt.compareTo(a.addedAt);
      return time != 0 ? time : a.id.compareTo(b.id);
    });
  return result.take(3).toList();
}

Recommendation recommendNext(Iterable<MusicTrack> values) {
  final tracks = values.toList();
  if (tracks.isEmpty) {
    return const Recommendation(
      [],
      reason: 'Add tracks to get a suggestion.',
      fallback: true,
    );
  }
  final maxVotes = tracks
      .map((t) => t.votes)
      .fold<int>(0, (a, b) => a > b ? a : b);
  final maxListens = tracks
      .map((t) => t.listens)
      .fold<int>(0, (a, b) => a > b ? a : b);
  if (maxVotes <= 0 && maxListens <= 0) {
    return Recommendation(
      recentTracks(tracks),
      reason: 'Not enough listening or voting history. Showing recently added tracks.',
      fallback: true,
    );
  }
  double score(MusicTrack t) =>
      .7 * (maxVotes > 0 ? t.votes / maxVotes : 0) +
      .3 * (maxListens > 0 ? t.listens / maxListens : 0);
  tracks.sort((a, b) {
    final s = score(b).compareTo(score(a));
    if (s != 0) return s;
    final time = b.addedAt.compareTo(a.addedAt);
    return time != 0 ? time : a.id.compareTo(b.id);
  });
  final result = <MusicTrack>[];
  final artists = <String>{};
  for (final t in tracks) {
    if (artists.add(t.artist.trim().toLowerCase())) result.add(t);
    if (result.length == 3) break;
  }
  for (final t in tracks) {
    if (result.length == 3) break;
    if (!result.any((x) => x.id == t.id)) result.add(t);
  }
  return Recommendation(
    result,
    reason: 'Ranks room votes (70%) and recorded preview listens (30%), with different artists first. You can use recent order instead.',
    fallback: tracks.length < 3,
  );
}

double precisionAt3(List<String> ranking, Set<String> relevant) {
  if (ranking.isEmpty) return 0;
  return ranking.take(3).toSet().where(relevant.contains).length / 3;
}
