import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/domain/models.dart';

void main() {
  test('queue ties resolve by earliest addition then stable ID', () {
    final date = DateTime.utc(2026);
    MusicTrack t(String id, int votes, int day) => MusicTrack(
      id: id,
      title: id,
      artist: 'test',
      votes: votes,
      addedAt: date.add(Duration(days: day)),
    );
    expect(
      orderedQueue([t('b', 2, 0), t('a', 2, 0), t('c', 3, 1)]).map((e) => e.id),
      ['c', 'a', 'b'],
    );
  });
  test('validation rejects blank, invalid and boundary inputs', () {
    expect(validateEmail('x@y'), isNotNull);
    expect(validateEmail('x@y.com'), isNull);
    expect(validateName(' '), isNotNull);
    expect(validateName('a' * 61), isNotNull);
    expect(validateMessage('x' * 501), isNotNull);
    expect(validateMessage('x' * 500), isNull);
  });
  test('profile updates preserve identity and preferences', () {
    const p = ListenerProfile(
      id: 'u',
      name: 'Om',
      moods: ['Chill'],
      darkMode: true,
    );
    final changed = p.copyWith(name: 'New');
    expect(changed.id, 'u');
    expect(changed.darkMode, true);
    expect(changed.moods, ['Chill']);
  });
}
