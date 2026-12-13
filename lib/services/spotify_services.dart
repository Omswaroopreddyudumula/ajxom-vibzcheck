import 'package:cloud_functions/cloud_functions.dart';
import 'package:vibzcheck/models/song_model.dart';
class SpotifyService {
  final FirebaseFunctions _functions;

  SpotifyService(this._functions);

  Future<List<SongModel>> searchTracks({
    required String query,
  }) async {
    final trimmedQuery = query.trim();

    if (trimmedQuery.isEmpty) {
      return [];
    }

    final callable =
        _functions.httpsCallable('spotifySearchTracks');

    final result = await callable.call({
      'query': trimmedQuery,
      'limit': 20,
    });

    final data = result.data as Map<Object?, Object?>;
    final tracks =
        data['tracks'] as List<Object?>? ?? [];

    return tracks.whereType<Map<Object?, Object?>>()
        .map(
          (track) => SongModel.fromSpotifyjson(
            Map<String, dynamic>.from(track),
          ),
        )
        .toList();
  }

  Future<List<String>> fetchArtistGenres({
    required List<String> artistIds,
  }) async {
    if (artistIds.isEmpty) {
      return [];
    }

    final callable =
        _functions.httpsCallable('spotifyGetArtistGenres');

    final result = await callable.call({
      'artistIds': artistIds.take(50).toList(),
    });

    final data = result.data as Map<Object?, Object?>;
    final genres =
        data['genres'] as List<Object?>? ?? [];

    return genres.whereType<String>().toList();
  }
}
