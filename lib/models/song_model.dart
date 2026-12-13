import 'package:cloud_firestore/cloud_firestore.dart';

class SongModel {
  final String spotifyTrackId;
  final String name;
  final List<String> artistName;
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
    this.genres = const [],
    this.moodTags = const [],
    required this.durationMs,
    required this.previewUrl,
    required this.metadataUpdatedAt,
  });

  factory SongModel.fromSpotifyjson(Map<String, dynamic> json) {
    final album = json['album'] as Map<String, dynamic>?;
    final images = album?['images'] as List<dynamic>? ?? [];
    final artists = json['artists'] as List<dynamic>? ?? [];

    return SongModel(
      spotifyTrackId: json['id'] as String,
      name: json['name'] as String,
      artistName: artists
          .map((artist) => (artist as Map<String, dynamic>)['name'] as String)
          .toList(),
      artistIds: artists
          .map((artist) => (artist as Map<String, dynamic>)['id'] as String)
          .toList(),
      album: album?['name'] as String?,
      albumArtURL: images.isNotEmpty ? images.first['url'] as String? : null,
      spotifyUri: json['uri'] as String,
      genres: List<String>.from(json['genres'] as List? ?? []),
      moodTags: List<String>.from(json['moodTags'] as List? ?? []),
      durationMs: json['duration_ms'] as int,
      previewUrl: json['preview_url'] as String?,
      metadataUpdatedAt: null,
    );
  }
  Map<String, dynamic> toFirestore() {
    return {
      'spotifyTrackId': spotifyTrackId,
      'name': name,
      'artistName': artistName,
      'artistIds': artistIds,
      'album': album,
      'albumArtURL': albumArtURL,
      'spotifyUri': spotifyUri,
      'genres': genres,
      'moodTags': moodTags,
      'durationMs': durationMs,
      'previewUrl': previewUrl,
      'metadataUpdatedAt': metadataUpdatedAt == null
          ? null
          : Timestamp.fromDate(metadataUpdatedAt!),
    };
  }

  factory SongModel.fromFirestore(Map<String, dynamic> data) {
    return SongModel(
      spotifyTrackId: data['spotifyTrackId'] as String,
      name: data['name'] as String,
      artistName: (data['artistName'] as List<dynamic>? ?? []).cast<String>(),
      artistIds: (data['artistIds'] as List<dynamic>? ?? []).cast<String>(),
      album: data['album'] as String?,
      albumArtURL: data['albumArtURL'] as String?,
      spotifyUri: data['spotifyUri'] as String,
      genres: (data['genres'] as List<dynamic>? ?? []).cast<String>(),
      moodTags: (data['moodTags'] as List<dynamic>? ?? []).cast<String>(),
      durationMs: data['durationMs'] as int,
      previewUrl: data['previewUrl'] as String?,
      metadataUpdatedAt: data['metadataUpdatedAt'] == null
          ? null
          : (data['metadataUpdatedAt'] as Timestamp).toDate(),
    );
  }
}
