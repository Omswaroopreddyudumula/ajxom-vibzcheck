import 'dart:async';
import 'dart:typed_data';

import '../domain/models.dart';
import '../domain/repository.dart';
import '../services/preview_cache.dart';

/// Explicit opt-in preview/test fixture. Never selected by the Firebase build.
class DemoRepository extends VibzRepository {
  DemoRepository({bool signedIn = false}) {
    if (signedIn) {
      current = const ListenerProfile(
        id: 'demo-om',
        name: 'Om',
        moods: ['Chill'],
      );
    }
    rooms = [
      const MusicRoom(
        id: 'study',
        name: 'Study Session',
        ownerId: 'demo-om',
        memberIds: ['demo-om', 'demo-aj'],
        trackCount: 3,
        tags: ['Chill', 'Focus'],
      ),
    ];
    tracks = {
      'study': List.generate(
        3,
        (i) => MusicTrack(
          id: 'demo-$i',
          title: ['Night Drive', 'Soft Focus', 'Morning Loop'][i],
          artist: 'Fictional Demo Artist ${i + 1}',
          addedAt: DateTime.utc(2026, 12, 12, 12, i),
          votes: 1,
          voterIds: ['demo-aj'],
          tags: [i == 2 ? 'Energy' : 'Chill'],
          listens: 3 - i,
          previewUrl: i == 0 ? syntheticPreviewUrl : null,
          cachePermitted: i == 0,
        ),
      ),
    };
    messages = {
      'study': [
        RoomMessage(
          id: 'm1',
          authorId: 'demo-aj',
          authorName: 'A.J.',
          text: 'Add something mellow for studying.',
          createdAt: DateTime.utc(2026, 12, 12, 12),
        ),
      ],
    };
  }
  @override
  bool get isDemo => true;
  final _changes = StreamController<void>.broadcast();
  ListenerProfile? current;
  late List<MusicRoom> rooms;
  late Map<String, List<MusicTrack>> tracks;
  late Map<String, List<RoomMessage>> messages;
  String? failNext;
  final sentTokens = <String>{};
  int _next = 1;
  void _check() {
    final error = failNext;
    failNext = null;
    if (error != null) throw ServiceFailure(error);
  }

  void _emit() => _changes.add(null);
  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  void _member(String id) {
    if (current == null ||
        !rooms.any((r) => r.id == id && r.contains(current!.id))) {
      throw const ServiceFailure('You are no longer a member of this room.');
    }
  }

  @override
  Stream<ListenerProfile?> get session => _watch(() => current);
  @override
  Future<void> signIn(String email, String password) async {
    _check();
    if (password == 'wrong') {
      throw const ServiceFailure('The email or password is incorrect.');
    }
    current = const ListenerProfile(
      id: 'demo-om',
      name: 'Om',
      moods: ['Chill'],
    );
    _emit();
  }

  @override
  Future<void> register(String name, String email, String password) async {
    await signIn(email, password);
    current = current!.copyWith(name: name.trim());
    _emit();
  }

  @override
  Future<void> signInWithGoogle() => signIn('demo@example.com', 'demo');
  @override
  Future<void> resetPassword(String email) async {
    _check();
  }

  @override
  Future<void> signOut() async {
    _check();
    current = null;
    _emit();
  }

  @override
  Stream<ListenerProfile> watchProfile(String uid) =>
      _watch(() => current ?? ListenerProfile(id: uid, name: 'Listener'));
  @override
  Stream<List<MusicRoom>> watchRooms(String uid) =>
      _watch(() => rooms.where((r) => r.contains(uid)).toList());
  @override
  Stream<MusicRoom?> watchRoom(String roomId) =>
      _watch(() => rooms.where((r) => r.id == roomId).firstOrNull);
  @override
  Future<String> createRoom(String name, List<String> tags) async {
    _check();
    final id = 'room-${_next++}';
    rooms.add(
      MusicRoom(
        id: id,
        name: name.trim(),
        ownerId: current!.id,
        memberIds: [current!.id],
        tags: tags,
      ),
    );
    tracks[id] = [];
    messages[id] = [];
    _emit();
    return id;
  }

  @override
  Future<String> joinRoom(String code) async {
    _check();
    if (code.trim().toUpperCase() != 'STUDY26') {
      throw const ServiceFailure('This invitation is invalid or expired.');
    }
    return 'study';
  }

  @override
  Future<String> inviteCode(String roomId) async {
    _check();
    _member(roomId);
    return 'STUDY26';
  }

  @override
  Future<void> leaveRoom(String id) async {
    _check();
    _member(id);
    final r = rooms.firstWhere((r) => r.id == id);
    if (r.isOwner(current!.id)) {
      throw const ServiceFailure('Transfer ownership before leaving the room.');
    }
    rooms = rooms
        .map(
          (r) => r.id != id
              ? r
              : MusicRoom(
                  id: r.id,
                  name: r.name,
                  ownerId: r.ownerId,
                  memberIds: r.memberIds
                      .where((u) => u != current!.id)
                      .toList(),
                  tags: r.tags,
                  trackCount: r.trackCount,
                ),
        )
        .toList();
    _emit();
  }

  @override
  Future<void> removeMember(String id, String uid) async {
    _check();
    _member(id);
    final r = rooms.firstWhere((r) => r.id == id);
    if (!r.isOwner(current!.id) || uid == r.ownerId) {
      throw const ServiceFailure('Only the owner can remove other members.');
    }
    rooms = rooms
        .map(
          (r) => r.id != id
              ? r
              : MusicRoom(
                  id: r.id,
                  name: r.name,
                  ownerId: r.ownerId,
                  memberIds: r.memberIds.where((u) => u != uid).toList(),
                  tags: r.tags,
                  trackCount: r.trackCount,
                ),
        )
        .toList();
    _emit();
  }

  @override
  Stream<List<MusicTrack>> watchTracks(String id) =>
      _watch(() => orderedQueue(tracks[id] ?? []));
  @override
  Future<List<MusicTrack>> searchTracks(String query) async {
    _check();
    return List.generate(
          6,
          (i) => MusicTrack(
            id: 'search-$i',
            title: [
              'Quiet Orbit',
              'Amber Hour',
              'Coastal Run',
              'Paper Skies',
              'Slow Sunday',
              'City Lights',
            ][i],
            artist: 'Fictional Demo Artist',
            addedAt: DateTime.utc(2026),
            tags: [i.isEven ? 'Chill' : 'Energy'],
          ),
        )
        .where(
          (t) => '${t.title} ${t.artist}'.toLowerCase().contains(
            query.toLowerCase(),
          ),
        )
        .toList();
  }

  @override
  Future<void> addTrack(String id, MusicTrack t) async {
    _check();
    _member(id);
    if (tracks[id]!.any((x) => x.id == t.id)) {
      throw const ServiceFailure('This track is already in the room.');
    }
    tracks[id]!.add(t);
    rooms = rooms
        .map(
          (r) => r.id != id
              ? r
              : MusicRoom(
                  id: r.id,
                  name: r.name,
                  ownerId: r.ownerId,
                  memberIds: r.memberIds,
                  tags: r.tags,
                  trackCount: tracks[id]!.length,
                ),
        )
        .toList();
    _emit();
  }

  @override
  Future<void> removeTrack(String id, String trackId) async {
    _check();
    _member(id);
    if (!rooms.firstWhere((r) => r.id == id).isOwner(current!.id)) {
      throw const ServiceFailure('Only the room owner can remove tracks.');
    }
    tracks[id]!.removeWhere((t) => t.id == trackId);
    rooms = rooms
        .map(
          (r) => r.id != id
              ? r
              : MusicRoom(
                  id: r.id,
                  name: r.name,
                  ownerId: r.ownerId,
                  memberIds: r.memberIds,
                  tags: r.tags,
                  trackCount: tracks[id]!.length,
                ),
        )
        .toList();
    _emit();
  }

  @override
  Future<void> setVote(String id, String trackId, bool selected) async {
    _check();
    _member(id);
    tracks[id] = tracks[id]!.map((t) {
      if (t.id != trackId) return t;
      final voters = t.voterIds.toSet();
      selected ? voters.add(current!.id) : voters.remove(current!.id);
      return t.withVotes(voters.toList());
    }).toList();
    _emit();
  }

  @override
  Future<void> recordListen(String roomId, String trackId) async {
    _check();
  }

  @override
  Stream<List<RoomMessage>> watchMessages(String id) =>
      _watch(() => List.unmodifiable(messages[id] ?? []));
  @override
  Future<void> sendMessage(String id, String text, String token) async {
    _check();
    _member(id);
    if (!sentTokens.add(token)) return;
    messages[id]!.add(
      RoomMessage(
        id: token,
        authorId: current!.id,
        authorName: current!.name,
        text: text.trim(),
        createdAt: DateTime.now(),
      ),
    );
    _emit();
  }

  @override
  Future<void> updateProfile(ListenerProfile p) async {
    _check();
    current = p;
    _emit();
  }

  @override
  Future<String> uploadAvatar(
    Uint8List bytes,
    String mimeType,
    void Function(double) progress,
  ) async {
    _check();
    progress(1);
    throw const ServiceFailure(
      'Photo upload uses Firebase Storage in the connected app.',
    );
  }

  @override
  Future<void> event(
    String name, [
    Map<String, Object> parameters = const {},
  ]) async {}
  Future<void> dispose() => _changes.close();
}
