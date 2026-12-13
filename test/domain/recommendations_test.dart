import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/domain/models.dart';
import 'package:vibzcheck/domain/recommendations.dart';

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
    votes: votes,
    listens: listens,
    addedAt: DateTime.utc(2026, 12, day),
  );
  test('signals rank three relevant tracks over newest unvoted item', () {
    final items = [
      track('a', 5, 4, 1),
      track('b', 3, 3, 2),
      track('c', 2, 2, 3),
      track('d', 0, 0, 4),
    ];
    final r = recommendNext(items);
    expect(r.tracks.map((t) => t.id), ['a', 'b', 'c']);
    expect(
      precisionAt3(r.tracks.map((t) => t.id).toList(), {'a', 'b', 'c'}),
      1,
    );
    expect(
      precisionAt3(recentTracks(items).map((t) => t.id).toList(), {
        'a',
        'b',
        'c',
      }),
      closeTo(2 / 3, .001),
    );
  });
  test('empty and sparse histories have explicit fallbacks', () {
    expect(recommendNext([]).tracks, isEmpty);
    final r = recommendNext([track('a', 0, 0, 1), track('b', 0, 0, 2)]);
    expect(r.fallback, true);
    expect(r.tracks.first.id, 'b');
  });
  test(
    'different artists get first opportunity without dropping remaining items',
    () {
      final r = recommendNext([
        track('a', 5, 2, 1, artist: 'same'),
        track('b', 4, 2, 2, artist: 'same'),
        track('c', 3, 2, 3),
        track('d', 2, 2, 4),
      ]);
      expect(r.tracks.map((t) => t.id), ['a', 'c', 'd']);
    },
  );
  test(
    'precision at three has fixed denominator and does not double-count IDs',
    () {
      expect(precisionAt3(['a', 'a', 'b'], {'a', 'b'}), closeTo(2 / 3, .001));
      expect(precisionAt3([], {}), 0);
    },
  );
  test(
    'counterexample exposes historical preference missing a new relevant item',
    () {
      final items = [
        track('old', 10, 10, 1),
        track('b', 8, 8, 2),
        track('c', 7, 7, 3),
        track('new', 0, 0, 4),
      ];
      expect(recommendNext(items).tracks.any((t) => t.id == 'new'), false);
      expect(recentTracks(items).first.id, 'new');
    },
  );
}
