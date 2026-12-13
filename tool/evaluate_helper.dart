import 'dart:convert';
import 'dart:io';

import 'package:vibzcheck/domain/models.dart';
import 'package:vibzcheck/domain/recommendations.dart';

// Fixed synthetic relevance labels; this is a reproducible logic evaluation,
// not a user study or a claim about general music preference.
void main() {
  MusicTrack track(
    String id,
    int votes,
    int listens,
    int day, {
    String? artist,
  }) => MusicTrack(
    id: id,
    title: id,
    artist: artist ?? id,
    addedAt: DateTime.utc(2026, 12, day),
    votes: votes,
    listens: listens,
  );
  final cases =
      <({String name, List<MusicTrack> tracks, Set<String> relevant})>[
        (
          name: 'established_room',
          tracks: [
            track('a', 5, 4, 1),
            track('b', 3, 3, 2),
            track('c', 2, 2, 3),
            track('d', 0, 0, 4),
          ],
          relevant: {'a', 'b', 'c'},
        ),
        (
          name: 'cold_start',
          tracks: [
            track('a', 0, 0, 1),
            track('b', 0, 0, 2),
            track('c', 0, 0, 3),
            track('d', 0, 0, 4),
          ],
          relevant: {'b', 'c', 'd'},
        ),
        (
          name: 'artist_diversity',
          tracks: [
            track('a', 5, 2, 1, artist: 'same'),
            track('b', 4, 2, 2, artist: 'same'),
            track('c', 3, 2, 3),
            track('d', 2, 2, 4),
          ],
          relevant: {'a', 'c', 'd'},
        ),
        (
          name: 'novelty_counterexample',
          tracks: [
            track('old', 10, 10, 1),
            track('b', 8, 8, 2),
            track('c', 7, 7, 3),
            track('new', 0, 0, 4),
          ],
          relevant: {'b', 'c', 'new'},
        ),
      ];
  final rows = cases.map((c) {
    final suggested = recommendNext(c.tracks);
    final ranked = suggested.tracks.map((t) => t.id).toList(),
        baseline = recentTracks(c.tracks).map((t) => t.id).toList();
    return {
      'case': c.name,
      'relevant': c.relevant.toList(),
      'suggested': ranked,
      'recency': baseline,
      'helper_precision_at_3': precisionAt3(ranked, c.relevant),
      'baseline_precision_at_3': precisionAt3(baseline, c.relevant),
      'fallback': suggested.fallback,
    };
  }).toList();
  double average(String key) =>
      rows.fold<double>(0, (sum, r) => sum + (r[key] as double)) / rows.length;
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'dataset': 'four fixed synthetic scenarios',
      'metric': 'precision@3',
      'cases': rows,
      'mean_helper_precision_at_3': average('helper_precision_at_3'),
      'mean_baseline_precision_at_3': average('baseline_precision_at_3'),
      'failure': 'Novelty counterexample: unvoted new tracks may be missed; users can select recent order.',
    }),
  );
}
