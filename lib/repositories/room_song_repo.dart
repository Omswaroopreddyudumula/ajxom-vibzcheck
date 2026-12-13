import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/room_songs_model.dart';
import '../models/song_model.dart';
import 'song_repo.dart';

class RoomSongRepo{
  final FirebaseFirestore _firestore;
  final SongRepo _songRepository;

  RoomSongRepo(
    this._firestore,
    this._songRepository,
  );
  CollectionReference<Map<String, dynamic>> roomSongs(
    String roomId,
  ) {
    return _firestore.collection('rooms').doc(roomId).collection('songs');
  }

  Stream<List<RoomSongModel>> watchRoomSongs(String roomId) {
    return roomSongs(roomId)
        .orderBy('queuePosition')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((document) {
        return RoomSongModel.fromFirestore(
          document.id,
          roomId as Map<String, dynamic>,
          jsonEncode(document.data()),
        );
      }).toList();
    });
  }

  Stream<RoomSongModel?> watchRoomSong({
    required String roomId,
    required String roomSongId,
  }) {
    return roomSongs(roomId).doc(roomSongId).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return RoomSongModel.fromFirestore(
        snapshot.id,
        roomId as Map<String,dynamic>,
        jsonEncode(snapshot.data()!),
      );
    });
  }

  Future<void> addSongToRoom({
    required String roomId,
    required String uid,
    required SongModel song,
  }) async {
    final songReference =
        roomSongs(roomId).doc(song.spotifyTrackId);

    final existingSong = await songReference.get();

    if (existingSong.exists) {
      throw Exception('This track is already in the room.');
    }

    await _songRepository.cacheSong(song);

    final queueSnapshot = await roomSongs(roomId).orderBy('queuePosition', descending: true).limit(1).get();

    final nextPosition = queueSnapshot.docs.isEmpty
        ? 1
        : (queueSnapshot.docs.first.data()['queuePosition'] as int) + 1;

    final now = DateTime.now();

    final batch = _firestore.batch();

    batch.set(songReference, {
      'spotifyTrackId': song.spotifyTrackId,
      'addedByUid': uid,
      'displayName': null,
      'voteCount': 0,
      'isCurrentlyPlaying': false,
      'isPlayed': false,
      'queuePosition': nextPosition,
      'addedAt': Timestamp.fromDate(now),
      'playedAt': null,
    });

    batch.update(
      _firestore.collection('rooms').doc(roomId),
      {
        'trackCount': FieldValue.increment(1),
      },
    );

    await batch.commit();
  }

  Future<void> removeSong({
    required String roomId,
    required String roomSongId,
  }) async {
    final batch = _firestore.batch();

    batch.delete(
      roomSongs(roomId).doc(roomSongId),
    );

    batch.update(
      _firestore.collection('rooms').doc(roomId),
      {
        'trackCount': FieldValue.increment(-1),
      },
    );

    await batch.commit();
  }

  Future<void> updateQueuePosition({
    required String roomId,
    required String roomSongId,
    required int queuePosition,
  }) async {
    await roomSongs(roomId).doc(roomSongId).update({
      'queuePosition': queuePosition,
    });
  }

  Future<void> markAsPlayed({
    required String roomId,
    required String roomSongId,
  }) async {
    await roomSongs(roomId).doc(roomSongId).update({
      'isCurrentlyPlaying': false,
      'isPlayed': true,
      'playedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setCurrentlyPlaying({
    required String roomId,
    required String roomSongId,
  }) async {
    final batch = _firestore.batch();

    final allSongs = await roomSongs(roomId).get();

    for (final document in allSongs.docs) {
      batch.update(document.reference, {
        'isCurrentlyPlaying':
            document.id == roomSongId,
      });
    }

    await batch.commit();
  }
}