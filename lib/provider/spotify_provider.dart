import 'package:flutter/foundation.dart';
import '../models/song_model.dart';
import '../services/spotify_services.dart';

class SpotifyProvider extends ChangeNotifier {
  final SpotifyService _spotifyService;

  List<SongModel> _searchResults = [];
  List<String> _artistGenres = [];

  bool _isSearching = false;
  bool _isLoadingGenres = false;

  String? _searchError;
  String? _genreError;

  int _searchRequestNumber = 0;

  SpotifyProvider(this._spotifyService);

  List<SongModel> get searchResults => _searchResults;
  List<String> get artistGenres => _artistGenres;

  bool get isSearching => _isSearching;
  bool get isLoadingGenres => _isLoadingGenres;

  String? get searchError => _searchError;
  String? get genreError => _genreError;

  Future<void> searchTracks(String query) async {
    final trimmedQuery = query.trim();

    if (trimmedQuery.isEmpty) {
      _searchRequestNumber++;

      _searchResults = [];
      _searchError = null;
      _isSearching = false;
      notifyListeners();
      return;
    }

    final requestNumber = ++_searchRequestNumber;

    _isSearching = true;
    _searchError = null;
    notifyListeners();

    try {
        final results =
          await _spotifyService.searchTracks(query: trimmedQuery);

      //ignore outdated requests
      if (requestNumber != _searchRequestNumber) {
        return;
      }

      _searchResults = results;
    } catch (error) {
      if (requestNumber != _searchRequestNumber) {
        return;
      }

      _searchResults = [];
      _searchError = error.toString();
    } finally {
      if (requestNumber == _searchRequestNumber) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadArtistGenres(
    List<String> artistIds,
  ) async {
    if (artistIds.isEmpty) {
      _artistGenres = [];
      _genreError = null;
      _isLoadingGenres = false;
      notifyListeners();
      return;
    }

    _isLoadingGenres = true;
    _genreError = null;
    notifyListeners();

    try {
      _artistGenres = await _spotifyService.fetchArtistGenres(artistIds: artistIds);
    } catch (error) {
      _artistGenres = [];
      _genreError = error.toString();
    } finally {
      _isLoadingGenres = false;
      notifyListeners();
    }
  }
}