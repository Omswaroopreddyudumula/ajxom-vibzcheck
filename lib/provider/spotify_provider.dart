import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/song_model.dart';
import '../services/spotify_service.dart';

class SpotifyProvider extends ChangeNotifier {
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  final SpotifyService _spotifyService;

  List<SongModel> _searchResults = [];
  List<String> _artistGenres = [];

  bool _isSearching = false;
  bool _isLoadingGenres = false;

  String? _searchError;
  String? _genreError;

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
      _searchResults = [];
      _searchError = null;
      notifyListeners();
      return;
    }

    _isSearching = true;
    _searchError = null;
    notifyListeners();

    try {
      _searchResults = await _spotifyService.searchTracks(trimmedQuery);
    } catch (error) {
      _searchResults = [];
      _searchError = error.toString();
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  Future<void> loadArtistGenres(List<String> artistIds) async {
    if (artistIds.isEmpty) {
      _artistGenres = [];
      notifyListeners();
      return;
    }

    _isLoadingGenres = true;
    _genreError = null;
    notifyListeners();

    try {
      _artistGenres = await _spotifyService.fetchArtistGenres(artistIds);
    } catch (error) {
      _artistGenres = [];
      _genreError = error.toString();
    } finally {
      _isLoadingGenres = false;
      notifyListeners();
    }
  }
}
