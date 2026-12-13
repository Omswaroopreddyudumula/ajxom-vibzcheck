import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/room_songs_model.dart';
import '../models/song_model.dart';
import '../repositories/room_song_repo.dart';

class RoomSongProvider extends ChangeNotifier {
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

  final RoomSongRepo _repository;

  List<RoomSongModel> _roomSongs = [];
  bool _isLoading = false;
  String? _error;

  RoomSongProvider(this._repository);

  List<RoomSongModel> get roomSongs => _roomSongs;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void listenToRoomSongs(String roomId) {
    _isLoading = true;
    notifyListeners();
    _subscriptions.add(
      _repository
          .watchRoomSongs(roomId)
          .listen(
            (roomSongs) {
              _roomSongs = roomSongs;
              _isLoading = false;
              _error = null;
              notifyListeners();
            },
            onError: (error) {
              _error = error.toString();
              _isLoading = false;
              notifyListeners();
            },
          ),
    );
  }

  Future<void> addSong({
    required String roomId,
    required String uid,
    required SongModel song,
  }) {
    return _repository.addSongToRoom(roomId: roomId, uid: uid, song: song);
  }

  Future<void> removeSong({
    required String roomId,
    required String roomSongId,
  }) {
    return _repository.removeSong(roomId: roomId, roomSongId: roomSongId);
  }

  Future<void> reorderSong({
    required String roomId,
    required String roomSongId,
    required int queuePosition,
  }) {
    return _repository.updateQueuePosition(
      roomId: roomId,
      roomSongId: roomSongId,
      queuePosition: queuePosition,
    );
  }

  Future<void> markAsPlayed({
    required String roomId,
    required String roomSongId,
  }) {
    return _repository.markAsPlayed(roomId: roomId, roomSongId: roomSongId);
  }
}
