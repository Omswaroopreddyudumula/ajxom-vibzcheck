import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/models.dart';
import '../domain/repository.dart';
import '../services/auth_services.dart' as aj_auth;

/// Mapping boundary: callables and collection fields must be agreed with backend.
/// No Cloud Functions, security rules or deployed resources are modified here.
class FirebaseVibzRepository extends VibzRepository {
  FirebaseVibzRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : auth = auth ?? FirebaseAuth.instance,
       db = firestore ?? FirebaseFirestore.instance,
       functions = functions ?? FirebaseFunctions.instance;
  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final FirebaseFunctions functions;
  String get uid =>
      auth.currentUser?.uid ??
      (throw const ServiceFailure('Sign in to continue.'));
  @override
  Stream<ListenerProfile?> get session => auth.authStateChanges().map(
    (u) => u == null
        ? null
        : ListenerProfile(
            id: u.uid,
            name: u.displayName ?? 'Listener',
            photoUrl: u.photoURL,
          ),
  );
  Future<T> _safe<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      throw ServiceFailure(switch (e.code) {
        'permission-denied' => 'You do not have permission for this action.',
        'unavailable' ||
        'network-request-failed' => 'Connection unavailable. Please try again.',
        'not-found' || 'unimplemented' =>
          'This service is not available yet. Please try again later.',
        'already-exists' => 'This item is already in the room.',
        'invalid-argument' => 'Check the details and try again.',
        'resource-exhausted' =>
          'Service limit reached. Please try again later.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'The email or password is incorrect.',
        'email-already-in-use' => 'An account already exists for this email.',
        'weak-password' => 'Use a stronger password of at least 8 characters.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Could not complete this action. Please try again.',
      });
    }
  }

  Future<dynamic> _call(String name, Map<String, dynamic> data) =>
      _safe(() async => (await functions.httpsCallable(name).call(data)).data);
  @override
  Future<void> signIn(String email, String password) =>
      _safe(() => aj_auth.signIn(email, password));
  @override
  Future<void> register(String name, String email, String password) =>
      _safe(() async {
        final result = await aj_auth.register(email, password);
        await result.user!.updateDisplayName(name.trim());
        await db.collection('users').doc(uid).set({
          'displayName': name.trim(),
          'moods': <String>[],
          'notifications': false,
          'darkMode': false,
        }, SetOptions(merge: true));
      });
  @override
  Future<void> signInWithGoogle() => _safe(() async {
    if (kIsWeb) {
      await auth.signInWithPopup(GoogleAuthProvider());
    } else {
      await GoogleSignIn.instance.initialize();
      final user = await GoogleSignIn.instance.authenticate();
      await auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: user.authentication.idToken),
      );
    }
  });
  @override
  Future<void> resetPassword(String email) =>
      _safe(() => auth.sendPasswordResetEmail(email: email.trim()));
  @override
  Future<void> signOut() => _safe(aj_auth.signOut);
  List<String> _strings(dynamic v) =>
      v is List ? v.whereType<String>().toList() : [];
  int _number(dynamic v) => v is num ? v.toInt() : 0;
  DateTime _date(dynamic v) => v is Timestamp
      ? v.toDate()
      : DateTime.tryParse('$v') ?? DateTime.fromMillisecondsSinceEpoch(0);
  ListenerProfile _profile(String id, Map<String, dynamic> m) =>
      ListenerProfile(
        id: id,
        name:
            m['displayName'] as String? ??
            auth.currentUser?.displayName ??
            'Listener',
        photoUrl: m['photoUrl'] as String?,
        moods: _strings(m['moods']),
        notifications: m['notifications'] == true,
        darkMode: m['darkMode'] == true,
      );
  MusicRoom _room(String id, Map<String, dynamic> m) => MusicRoom(
    id: id,
    name: m['name'] as String? ?? 'Music room',
    ownerId: m['ownerId'] as String? ?? '',
    memberIds: _strings(m['memberIds']),
    trackCount: _number(m['trackCount']),
    tags: _strings(m['tags']),
  );
  MusicTrack _track(String id, Map<String, dynamic> m) => MusicTrack(
    id: id,
    title: m['title'] as String? ?? 'Untitled track',
    artist: m['artist'] as String? ?? 'Unknown artist',
    addedAt: _date(m['addedAt']),
    artworkUrl: m['artworkUrl'] as String?,
    spotifyUrl: m['spotifyUrl'] as String?,
    previewUrl: m['previewUrl'] as String?,
    votes: _number(m['voteCount']),
    voterIds: _strings(m['voterIds']),
    tags: _strings(m['tags']),
    listens: _number(m['listenCount']),
    cachePermitted: m['cachePermitted'] == true,
  );
  @override
  Stream<ListenerProfile> watchProfile(String uid) => db
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((d) => _profile(uid, d.data() ?? {}));
  @override
  Stream<List<MusicRoom>> watchRooms(String uid) => db
      .collection('rooms')
      .where('memberIds', arrayContains: uid)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => _room(d.id, d.data())).toList()
              ..sort((a, b) => a.name.compareTo(b.name)),
      );
  @override
  Stream<MusicRoom?> watchRoom(String id) => db
      .collection('rooms')
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? _room(d.id, d.data()!) : null);
  @override
  Future<String> createRoom(String name, List<String> tags) async {
    final r = await _call('createRoom', {'name': name.trim(), 'tags': tags});
    return r['roomId'] as String;
  }

  @override
  Future<String> joinRoom(String code) async {
    final r = await _call('joinRoom', {'code': code.trim().toUpperCase()});
    return r['roomId'] as String;
  }

  @override
  Future<String> inviteCode(String roomId) async {
    final r = await _call('getRoomInvite', {'roomId': roomId});
    return r['code'] as String;
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    await _call('leaveRoom', {'roomId': roomId});
  }

  @override
  Future<void> removeMember(String roomId, String uid) async {
    await _call('removeRoomMember', {'roomId': roomId, 'userId': uid});
  }

  @override
  Stream<List<MusicTrack>> watchTracks(String roomId) => db
      .collection('rooms')
      .doc(roomId)
      .collection('tracks')
      .snapshots()
      .map((s) => orderedQueue(s.docs.map((d) => _track(d.id, d.data()))));
  @override
  Future<List<MusicTrack>> searchTracks(String query) async {
    final r = await _call('searchSpotify', {'query': query.trim()});
    return (r['tracks'] as List)
        .map((m) => _track(m['id'] as String, Map<String, dynamic>.from(m)))
        .toList();
  }

  @override
  Future<void> addTrack(String roomId, MusicTrack track) async {
    await _call('addRoomTrack', {'roomId': roomId, 'spotifyId': track.id});
  }

  @override
  Future<void> removeTrack(String roomId, String trackId) async {
    await _call('removeRoomTrack', {'roomId': roomId, 'trackId': trackId});
  }

  @override
  Future<void> setVote(String roomId, String trackId, bool selected) async {
    await _call('setTrackVote', {
      'roomId': roomId,
      'trackId': trackId,
      'selected': selected,
    });
  }

  @override
  Future<void> recordListen(String roomId, String trackId) async {
    await _call('recordTrackListen', {'roomId': roomId, 'trackId': trackId});
  }

  @override
  Stream<List<RoomMessage>> watchMessages(String roomId) => db
      .collection('rooms')
      .doc(roomId)
      .collection('messages')
      .orderBy('createdAt')
      .limitToLast(100)
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => s.docs.map((d) {
          final m = d.data();
          return RoomMessage(
            id: d.id,
            authorId: m['authorId'] as String? ?? '',
            authorName: m['authorName'] as String? ?? 'Listener',
            text: m['text'] as String? ?? '',
            createdAt: _date(m['createdAt']),
            pending: d.metadata.hasPendingWrites,
          );
        }).toList(),
      );
  @override
  Future<void> sendMessage(String roomId, String text, String requestId) async {
    await _call('sendRoomMessage', {
      'roomId': roomId,
      'text': text.trim(),
      'requestId': requestId,
    });
  }

  @override
  Future<void> updateProfile(ListenerProfile p) => _safe(
    () => db.collection('users').doc(uid).set({
      'displayName': p.name.trim(),
      'moods': p.moods,
      'notifications': p.notifications,
      'darkMode': p.darkMode,
    }, SetOptions(merge: true)),
  );
  @override
  Future<String> uploadAvatar(
    Uint8List bytes,
    String mimeType,
    void Function(double) progress,
  ) => _safe(() async {
    if (bytes.length > 5 * 1024 * 1024) {
      throw const ServiceFailure('Choose an image smaller than 5 MB.');
    }
    final ref = FirebaseStorage.instance.ref('users/$uid/avatar');
    final task = ref.putData(bytes, SettableMetadata(contentType: mimeType));
    final sub = task.snapshotEvents.listen((s) {
      if (s.totalBytes > 0) progress(s.bytesTransferred / s.totalBytes);
    });
    try {
      await task;
      final url = await ref.getDownloadURL();
      await db.collection('users').doc(uid).set({
        'photoUrl': url,
      }, SetOptions(merge: true));
      return url;
    } finally {
      await sub.cancel();
    }
  });
  @override
  Future<void> event(
    String name, [
    Map<String, Object> parameters = const {},
  ]) async {
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: parameters,
      );
    } catch (_) {
      /* Telemetry must not block a user action. */
    }
  }
}
