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
}