import 'package:cloud_functions/cloud_functions.dart';

import '../models/song_model.dart';
import '../domain/models.dart';

/// Spotify credentials stay in server-side Secret Manager.
class SpotifyService {
  SpotifyService({FirebaseFunctions? functions})
    : functions = functions ?? FirebaseFunctions.instance;
  final FirebaseFunctions functions;
  Future<List<SongModel>> searchTracks(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    if (trimmed.length > 100) {
      throw const ServiceFailure('Use 100 characters or fewer.');
    }
    final result = await functions.httpsCallable('spotifySearchTracks').call({
      'query': trimmed,
      'limit': 20,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final tracks = data['tracks'];
    if (tracks is! List) {
      throw const ServiceFailure(
        'Spotify returned an invalid search response.',
      );
    }
    return tracks
        .whereType<Map>()
        .map((m) => SongModel.fromSpotifyjson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<List<String>> fetchArtistGenres(List<String> ids) async {
    if (ids.isEmpty) return [];
    final result = await functions.httpsCallable('spotifyGetArtistGenres').call(
      {'artistIds': ids.take(50).toList()},
    );
    return (result.data['genres'] as List? ?? []).whereType<String>().toList();
  }
}
