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
    return voteCollection(roomId, roomSongId)
        .doc(uid)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return VoteModel.fromFirestore(
        snapshot.id,
        snapshot.data()!,
      );
    });
  }

  Future<void> setVote({
    required String roomId,
    required String roomSongId,
    required String spotifyTrackId,
    required String uid,
    required int voteValue,
  }) async {
    if (voteValue != 1 && voteValue != -1) {
      throw ArgumentError(
        'voteValue must be 1 or -1.',
      );
    }

    final trackReference = roomSongReference(
      roomId: roomId,
      roomSongId: roomSongId,
    );

    final voteReference =
        voteCollection(roomId, roomSongId).doc(uid);

    await _firestore.runTransaction((transaction) async {
      final trackSnapshot =
          await transaction.get(trackReference);

      final existingVote =
          await transaction.get(voteReference);

      if (!trackSnapshot.exists) {
        throw Exception('Room track does not exist.');
      }

      final currentVoteCount =
          (trackSnapshot.data()?['voteCount'] as int? ?? 0);

      int voteDifference = voteValue;

      if (existingVote.exists) {
        final previousValue =
            (existingVote.data()?['voteValue'] as int? ?? 0);

        voteDifference = voteValue - previousValue;
      }

      transaction.set(voteReference, {
        'spotifyTrackId': spotifyTrackId,
        'roomId': roomId,
        'roomSongId': roomSongId,
        'uid': uid,
        'voteValue': voteValue,
        'votedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(trackReference, {
        'voteCount':
            currentVoteCount + voteDifference,
      });
    });
  }

  Future<void> removeVote({
    required String roomId,
    required String roomSongId,
    required String uid,
  }) async {
    final trackReference = roomSongReference(
      roomId: roomId,
      roomSongId: roomSongId,
    );

    final voteReference =
        voteCollection(roomId, roomSongId).doc(uid);

    await _firestore.runTransaction((transaction) async {
      final trackSnapshot =
          await transaction.get(trackReference);

      final existingVote =
          await transaction.get(voteReference);

      if (!existingVote.exists) {
        return;
      }

      final previousValue =
          (existingVote.data()?['voteValue'] as int? ?? 0);

      final currentVoteCount =
          (trackSnapshot.data()?['voteCount'] as int? ?? 0);

      transaction.delete(voteReference);

      transaction.update(trackReference, {
        'voteCount':
            currentVoteCount - previousValue,
      });
    });
  }
}