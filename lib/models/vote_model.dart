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
}