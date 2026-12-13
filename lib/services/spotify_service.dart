import 'package:cloud_functions/cloud_functions.dart';

import '../models/song_model.dart';

/// Spotify credentials stay in server-side Secret Manager.
class SpotifyService {
  SpotifyService({FirebaseFunctions? functions})
    : functions = functions ?? FirebaseFunctions.instance;
  final FirebaseFunctions functions;
  Future<List<SongModel>> searchTracks(String query) async {
    final result = await functions.httpsCallable('spotifySearchTracks').call({
      'query': query.trim(),
    });
    return (result.data['tracks'] as List)
        .map((m) => SongModel.fromSpotifyjson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<List<String>> fetchArtistGenres(List<String> ids) async {
    final result = await functions.httpsCallable('spotifyGetArtistGenres').call(
      {'artistIds': ids},
    );
    return List<String>.from(result.data['genres']);
  }
}
