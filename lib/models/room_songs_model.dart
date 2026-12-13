import 'package:cloud_firestore/cloud_firestore.dart';

class RoomSongModel {
  final String spotifyTrackId;
  final String roomSongId;
  final String roomId;
  final String addedbyUid;
  final String? displayName;
  final int voteCount;
  final bool isCurrentlyPlaying;
  final bool isPlayed;
  final int queuePosition;
  final DateTime addedAt;
  final DateTime? playedAt;

  const RoomSongModel({
    required this.spotifyTrackId,
    required this.roomSongId,
    required this.roomId,
    required this.addedbyUid,
    required this.displayName,
    required this.voteCount,
    required this.isCurrentlyPlaying,
    required this.isPlayed,
    required this.queuePosition,
    required this.addedAt,
    required this.playedAt,
  });
  factory RoomSongModel.fromFirestore(
    String roomSongId,
    Map<String, dynamic> data,
    String roomId,
  ) {
    return RoomSongModel(
      roomSongId: roomSongId,
      roomId: roomId,
      spotifyTrackId: data['spotifyTrackId'] as String,
      addedbyUid: data['addedByUid'] as String,
      displayName: data['displayName'] as String?,
      voteCount: data['voteCount'] as int? ?? 0,
      isCurrentlyPlaying: data['isCurrentlyPlaying'] as bool? ?? false,
      isPlayed: data['isPlayed'] as bool? ?? false,
      queuePosition: data['queuePosition'] as int? ?? 0,
      addedAt: (data['addedAt'] as Timestamp).toDate(),
      playedAt: data['playedAt'] == null
          ? null
          : (data['playedAt'] as Timestamp).toDate(),
    );
  }
}
