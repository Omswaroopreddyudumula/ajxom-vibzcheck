class SongModel{
  final String spotifyTrackId;
  final String name;
  final List <String> artistName;
  final List<String> artistIds;
  final String? album;
  final String? albumArtURL;
  final String spotifyUri;
  final List<String> genres;
  final List<String> moodTags;
  final int durationMs;
  final String? previewUrl;
  final DateTime? metadataUpdatedAt;

  const SongModel({
    required this.spotifyTrackId,
    required this.name,
    required this.artistName,
    required this.artistIds,
    required this.album,
    required this.albumArtURL,
    required this.spotifyUri,
    required this.genres,
    required this.moodTags,
    required this.durationMs,
    required this.previewUrl,
    required this.metadataUpdatedAt,
  });
}