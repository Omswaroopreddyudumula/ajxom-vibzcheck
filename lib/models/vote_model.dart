import 'package:cloud_firestore/cloud_firestore.dart';

class VoteModel {
  final String spotifyTrackId;
  final String voteId;
  final String roomId;
  final String roomSongId;
  final String uid;
  final int voteValue;
  final DateTime voteAt;

  const VoteModel({
    required this.spotifyTrackId,
    required this.voteId,
    required this.roomId,
    required this.roomSongId,
    required this.uid,
    required this.voteValue,
    required this.voteAt,
  });
  factory VoteModel.fromFirestore(
    String voteId,
    Map<String, dynamic> data,
  ) {
    return VoteModel(
      voteId: voteId,
      spotifyTrackId: data['spotifyTrackId'] as String,
      roomId: data['roomId'] as String,
      roomSongId: data['roomSongId'] as String,
      uid: data['uid'] as String,
      voteValue: data['voteValue'] as int,
      voteAt: (data['votedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'spotifyTrackId': spotifyTrackId,
      'roomId': roomId,
      'roomSongId': roomSongId,
      'uid': uid,
      'voteValue': voteValue,
      'votedAt': Timestamp.fromDate(voteAt),
    };
  }
}