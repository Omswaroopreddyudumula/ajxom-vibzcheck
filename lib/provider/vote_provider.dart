import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/vote_model.dart';
import '../repositories/vote_repo.dart';

class VoteProvider extends ChangeNotifier {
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

  final VoteRepo _repository;

  VoteModel? _currentUserVote;
  String? _error;

  VoteProvider(this._repository);

  VoteModel? get currentUserVote => _currentUserVote;
  String? get error => _error;

  void listenToCurrentUserVote({
    required String roomId,
    required String roomSongId,
    required String uid,
  }) {
    _subscriptions.add(
      _repository
          .watchUserVote(roomId: roomId, roomSongId: roomSongId, uid: uid)
          .listen(
            (vote) {
              _currentUserVote = vote;
              _error = null;
              notifyListeners();
            },
            onError: (error) {
              _error = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  Future<void> vote({
    required String roomId,
    required String roomSongId,
    required String spotifyTrackId,
    required String uid,
    required int voteValue,
  }) {
    return _repository.setVote(
      roomId: roomId,
      roomSongId: roomSongId,
      spotifyTrackId: spotifyTrackId,
      uid: uid,
      voteValue: voteValue,
    );
  }

  Future<void> removeVote({
    required String roomId,
    required String roomSongId,
    required String uid,
  }) {
    return _repository.removeVote(
      roomId: roomId,
      roomSongId: roomSongId,
      uid: uid,
    );
  }
}
