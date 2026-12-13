import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_analytics/firebase_analytics.dart';

import '../domain/models.dart';
import '../domain/repository.dart';
import '../services/auth_services.dart' as aj_auth;
import '../services/notification_registration.dart';
import '../services/spotify_service.dart';
import '../models/song_model.dart';

import 'dart:async';

/// Mapping boundary: callables and collection fields must be agreed with backend.
/// No Cloud Functions, security rules or deployed resources are modified here.
class FirebaseVibzRepository extends VibzRepository {
  FirebaseVibzRepository({
    FirebaseApp? app,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : auth = auth ?? FirebaseAuth.instanceFor(app: app ?? Firebase.app()),
       db =
           firestore ??
           FirebaseFirestore.instanceFor(app: app ?? Firebase.app()),
       functions =
           functions ??
           FirebaseFunctions.instanceFor(app: app ?? Firebase.app()),
       storage = FirebaseStorage.instanceFor(app: app ?? Firebase.app()),
       telemetryEnabled = app?.name != 'vibzcheck-emulator';
  final FirebaseStorage storage;
  final bool telemetryEnabled;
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
      _safe(() => aj_auth.signIn(email, password, auth: auth));
  @override
  Future<void> register(String name, String email, String password) =>
      _safe(() async {
        final result = await aj_auth.register(email, password, auth: auth);
        await result.user!.updateDisplayName(name.trim());
        await db.collection('users').doc(uid).set({
          'displayName': name.trim(),
          'preferredGenreTags': <String>[],
          'pushNotificationsEnabled': false,
          'email': email.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'darkMode': false,
        }, SetOptions(merge: true));
      });
  @override
  Future<void> signInWithGoogle() => _safe(() async {
    await aj_auth.AuthService(firebaseAuth: auth).signInWithGoogle();
  });
  @override
  Future<void> resetPassword(String email) =>
      _safe(() => auth.sendPasswordResetEmail(email: email.trim()));
  @override
  Future<void> signOut() => _safe(() async {
    if (telemetryEnabled && auth.currentUser != null) {
      await NotificationRegistration.detach(db, uid);
    }
    await aj_auth.signOut(auth: auth);
  });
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
        moods: _strings(m['preferredGenreTags']),
        notifications: m['pushNotificationsEnabled'] == true,
        darkMode: m['darkMode'] == true,
      );
  MusicRoom _room(String id, Map<String, dynamic> m) => MusicRoom(
    id: id,
    name: m['roomName'] as String? ?? 'Music room',
    ownerId: m['ownerId'] as String? ?? '',
    memberIds: _strings(m['memberIds']),
    trackCount: _number(m['trackCount']),
    tags: _strings(m['tags']),
  );
  MusicTrack _track(String id, Map<String, dynamic> m) => MusicTrack(
    id: id,
    title: m['name'] as String? ?? 'Untitled track',
    artist: _strings(m['artistName']).join(', '),
    addedAt: _date(m['addedAt']),
    artworkUrl: m['albumArtURL'] as String?,
    spotifyUrl: 'https://open.spotify.com/track/$id',
    previewUrl: m['previewUrl'] as String?,
    votes: _number(m['voteCount']),
    voterIds: _strings(m['voterIds']),
    tags: [..._strings(m['genres']), ..._strings(m['moodTags'])],
    listens: _number(m['listenCount']),
    cachePermitted: m['cachePermitted'] == true,
  );
  @override
  Stream<ListenerProfile> watchProfile(String uid) => db
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((d) => _profile(uid, d.data() ?? {}));
  // Membership documents are A.J.'s canonical source of room access.
  @override
  Stream<List<MusicRoom>> watchRooms(String userId) {
    return _combineDocuments(
      db.collection('userRooms').doc(userId).collection('rooms').snapshots(),
      (d) => watchRoom(d.id),
    );
  }

  @override
  Stream<MusicRoom?> watchRoom(String roomId) {
    return _combinePair(
      db.collection('rooms').doc(roomId).snapshots(),
      db
          .collection('roomMembers')
          .doc(roomId)
          .collection('members')
          .where('isActive', isEqualTo: true)
          .snapshots(),
      (room, members) => !room.exists
          ? null
          : _room(roomId, {
              ...room.data()!,
              'memberIds': members.docs.map((d) => d.id).toList(),
            }),
    );
  }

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
  Stream<List<MusicTrack>> watchTracks(String roomId) {
    return _combineDocuments(
      db
          .collection('rooms')
          .doc(roomId)
          .collection('songs')
          .orderBy('voteCount', descending: true)
          .orderBy('addedAt')
          .snapshots(),
      (song) => song.reference
          .collection('votes')
          .doc(uid)
          .snapshots()
          .map(
            (vote) => _track(song.id, {
              ...song.data(),
              'voterIds': vote.exists ? [uid] : <String>[],
            }),
          ),
    ).map(orderedQueue);
  }

  @override
  Future<List<MusicTrack>> searchTracks(String query) => _safe(() async {
    final songs = await SpotifyService(functions: functions)
        .searchTracks(query);
    return songs
        .map(
          (SongModel song) => _track(song.spotifyTrackId, {
            ...song.toFirestore(),
            'addedAt': Timestamp.now(),
          }),
        )
        .toList();
  });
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
      .orderBy('sentAt')
      .limitToLast(100)
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => s.docs.map((d) {
          final m = d.data();
          return RoomMessage(
            id: d.id,
            authorId: m['senderUid'] as String? ?? '',
            authorName: m['displayName'] as String? ?? 'Listener',
            text: m['text'] as String? ?? '',
            createdAt: _date(m['sentAt']),
            pending: d.metadata.hasPendingWrites,
          );
        }).toList(),
      );
  @override
  Future<void> sendMessage(String roomId, String text, String requestId) async {
    final userId = uid;
    final user = await db
        .collection('users')
        .doc(userId)
        .get(const GetOptions(source: Source.cache))
        .catchError((Object _) => db.collection('users').doc(userId).get());
    // The deterministic document id is the retry key. Firestore persists this
    // write offline; completion means accepted into the local pending queue.
    final write = db
        .collection('rooms')
        .doc(roomId)
        .collection('messages')
        .doc(requestId)
        .set({
          'senderUid': userId,
          'displayName':
              user.data()?['displayName'] ??
              auth.currentUser?.displayName ??
              'Listener',
          'messageType': 'text',
          'text': text.trim(),
          'relatedSpotifyTrackId': null,
          'sentAt': FieldValue.serverTimestamp(),
        });
    await write.timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  @override
  Future<void> updateProfile(ListenerProfile p) => _safe(
    () => db.collection('users').doc(uid).set({
      'displayName': p.name.trim(),
      'preferredGenreTags': p.moods,
      'pushNotificationsEnabled': p.notifications,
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
    final ref = storage.ref('users/$uid/avatar');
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
    if (!telemetryEnabled) return;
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

/// Rebuild dynamic subscriptions when membership changes; dispose every listener.
Stream<List<T>> _combineDocuments<T>(
  Stream<QuerySnapshot<Map<String, dynamic>>> source,
  Stream<T?> Function(QueryDocumentSnapshot<Map<String, dynamic>>) child,
) {
  late StreamController<List<T>> controller;
  StreamSubscription<dynamic>? outer;
  final subscriptions = <StreamSubscription<dynamic>>[];
  var generation = 0;
  controller = StreamController<List<T>>(
    onListen: () {
      outer = source.listen((snapshot) async {
        final current = ++generation;
        for (final s in subscriptions) {
          await s.cancel();
        }
        subscriptions.clear();
        if (current != generation) return;
        final values = <int, T?>{};
        if (snapshot.docs.isEmpty) {
          controller.add([]);
          return;
        }
        for (var i = 0; i < snapshot.docs.length; i++) {
          final index = i;
          subscriptions.add(
            child(snapshot.docs[i]).listen((value) {
              if (current != generation || controller.isClosed) return;
              values[index] = value;
              if (values.length == snapshot.docs.length) {
                controller.add([
                  for (var j = 0; j < snapshot.docs.length; j++)
                    if (values[j] != null) values[j] as T,
                ]);
              }
            }, onError: controller.addError),
          );
        }
      }, onError: controller.addError);
    },
    onCancel: () async {
      generation++;
      await outer?.cancel();
      for (final s in subscriptions) {
        await s.cancel();
      }
    },
  );
  return controller.stream;
}

Stream<R> _combinePair<A, B, R>(
  Stream<A> first,
  Stream<B> second,
  R Function(A, B) combine,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? a;
  StreamSubscription<B>? b;
  A? av;
  B? bv;
  var hasA = false, hasB = false;
  void emit() {
    if (hasA && hasB && !controller.isClosed) {
      controller.add(combine(av as A, bv as B));
    }
  }

  controller = StreamController<R>(
    onListen: () {
      a = first.listen((v) {
        av = v;
        hasA = true;
        emit();
      }, onError: controller.addError);
      b = second.listen((v) {
        bv = v;
        hasB = true;
        emit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      await a?.cancel();
      await b?.cancel();
    },
  );
  return controller.stream;
}
