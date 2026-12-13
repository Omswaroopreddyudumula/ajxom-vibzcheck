import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/room_songs_model.dart';
import '../models/song_model.dart';
import 'song_repo.dart';

class RoomSongRepo {
  final FirebaseFirestore _firestore;

  RoomSongRepo(this._firestore, SongRepo songRepository);
  CollectionReference<Map<String, dynamic>> roomSongs(String roomId) {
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
              document.data(),
              roomId,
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

      return RoomSongModel.fromFirestore(snapshot.id, snapshot.data()!, roomId);
    });
  }

  Future<void> addSongToRoom({
    required String roomId,
    required String uid,
    required SongModel song,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('addRoomTrack').call({
      'roomId': roomId,
      'spotifyId': song.spotifyTrackId,
    });
  }

  Future<void> removeSong({
    required String roomId,
    required String roomSongId,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('removeRoomTrack').call({
      'roomId': roomId,
      'trackId': roomSongId,
    });
  }

  Future<void> updateQueuePosition({
    required String roomId,
    required String roomSongId,
    required int queuePosition,
  }) async {
    await roomSongs(roomId)
        .doc(roomSongId)
        .update({'queuePosition': queuePosition});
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
        'isCurrentlyPlaying': document.id == roomSongId,
      });
    }

    await batch.commit();
  }
}
