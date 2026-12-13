import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/data/demo_repository.dart';
import 'package:vibzcheck/domain/models.dart';

// These verify the frontend fixture, not deployed Firebase security rules.
void main() {
  late DemoRepository repo;
  setUp(() => repo = DemoRepository(signedIn: true));
  tearDown(() => repo.dispose());

  test(
    'same selected vote is idempotent and revocation restores count',
    () async {
      await repo.setVote('study', 'demo-0', true);
      await repo.setVote('study', 'demo-0', true);
      expect(repo.tracks['study']!.first.votes, 2);
      await repo.setVote('study', 'demo-0', false);
      expect(repo.tracks['study']!.first.votes, 1);
    },
  );
  test('duplicate track is rejected and removal updates room count', () async {
    final track = repo.tracks['study']!.first;
    await expectLater(
      repo.addTrack('study', track),
      throwsA(isA<ServiceFailure>()),
    );
    await repo.removeTrack('study', track.id);
    expect(repo.rooms.first.trackCount, 2);
    expect(repo.tracks['study']!.length, 2);
  });
  test('non-owner cannot remove tracks or other members', () async {
    repo.current = const ListenerProfile(id: 'demo-aj', name: 'A.J.');
    await expectLater(
      repo.removeTrack('study', 'demo-0'),
      throwsA(isA<ServiceFailure>()),
    );
    await expectLater(
      repo.removeMember('study', 'demo-om'),
      throwsA(isA<ServiceFailure>()),
    );
  });
  test('retried message token creates one message', () async {
    await repo.sendMessage('study', 'First message', 'retry-token');
    await repo.sendMessage('study', 'First message', 'retry-token');
    expect(
      repo.messages['study']!.where((m) => m.id == 'retry-token').length,
      1,
    );
  });
  test('removed member cannot mutate the room', () async {
    await repo.removeMember('study', 'demo-aj');
    repo.current = const ListenerProfile(id: 'demo-aj', name: 'A.J.');
    await expectLater(
      repo.setVote('study', 'demo-0', true),
      throwsA(isA<ServiceFailure>()),
    );
    await expectLater(
      repo.sendMessage('study', 'Hello', 'removed'),
      throwsA(isA<ServiceFailure>()),
    );
  });
}
