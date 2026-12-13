import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/vote_model.dart';

class VoteRepo {
  final FirebaseFirestore _firestore;

  VoteRepo(this._firestore);

  DocumentReference<Map<String, dynamic>> roomSongReference({
    required String roomId,
    required String roomSongId,
  }) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('songs')
        .doc(roomSongId);
  }

  CollectionReference<Map<String, dynamic>> voteCollection(
    String roomId,
    String roomSongId,
  ) {
    return roomSongReference(
      roomId: roomId,
      roomSongId: roomSongId,
    ).collection('votes');
  }

  Stream<VoteModel?> watchUserVote({
    required String roomId,
    required String roomSongId,
    required String uid,
  }) {
    return voteCollection(roomId, roomSongId).doc(uid).snapshots().map((
      snapshot,
    ) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return VoteModel.fromFirestore(snapshot.id, snapshot.data()!);
    });
  }

  Future<void> setVote({
    required String roomId,
    required String roomSongId,
    required String spotifyTrackId,
    required String uid,
    required int voteValue,
  }) async {
    if (voteValue != 1) {
      throw ArgumentError('Use +1 to vote or removeVote to revoke.');
    }
    await FirebaseFunctions.instance.httpsCallable('setTrackVote').call({
      'roomId': roomId,
      'trackId': roomSongId,
      'selected': true,
    });
  }

  Future<void> removeVote({
    required String roomId,
    required String roomSongId,
    required String uid,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('setTrackVote').call({
      'roomId': roomId,
      'trackId': roomSongId,
      'selected': false,
    });
  }
}
