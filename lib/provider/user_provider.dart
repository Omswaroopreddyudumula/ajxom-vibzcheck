import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:vibzcheck/models/member_model.dart';
import 'package:vibzcheck/models/room_model.dart';
import '../models/user_model.dart';
import '../repositories/user_repository.dart';

class UserProvider extends ChangeNotifier {
  final UserRepo _repository;

  UserModel? _user;
  bool _isLoading = false;
  String? _error;

  UserProvider(this._repository)

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void listenToUser(String uid) {
    _repository.watchUser(uid).listen(
      (user) {
        _user = user;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (error) {
        _error = error.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  Future<void> updateDisplayName({
    required String uid,
    required String displayName,
  }) async {
    await _repository.updateDisplayName(
      uid: uid,
      displayName: displayName,
    );
  }

  Future<void> updateNotificationSettings({
    required String uid,
    required bool pushNotificationsEnabled,
    required bool roomActivityEnabled,
    required bool trackAddedEnabled,
    required bool trackVotedEnabled,
    required bool chatMessageEnabled,
  }) async {
    await _repository.updateNotificationSettings(
      uid: uid,
      pushNotificationsEnabled: pushNotificationsEnabled,
      roomActivityEnabled: roomActivityEnabled,
      trackAddedEnabled: trackAddedEnabled,
      trackVotedEnabled: trackVotedEnabled,
      chatMessageEnabled: chatMessageEnabled,
    );
  }

  Future<void> updatePreferredGenreTags({
    required String uid,
    required List<String> preferredGenreTags,
  }) async {
    await _repository.updatePreferredGenreTags(
      uid: uid,
      preferredGenreTags: preferredGenreTags,
    );
  }
}

  void listenToRoom(String roomId) {
    _repository.watchRoom(roomId).listen((room) {
      _selectedRoom = room;
      notifyListeners();
    });
  }

  void listenToMembership({
    required String roomId,
    required String uid,
  }) {
    _repository.watchMembership(
      roomId: roomId,
      uid: uid,
    ).listen((membership) {
      _membership = membership;
      notifyListeners();
    });
  }

  Future<String> createRoom({
    required String ownerUid,
    required String roomName,
    required bool isPublic,
  }) {
    return _repository.createRoom(
      ownerUid: ownerUid,
      roomName: roomName,
      isPublic: isPublic,
    );
  }

  Future<void> joinRoom({
    required String uid,
    required String inviteCode,
  }) {
    return _repository.joinRoomByInviteCode(
      uid: uid,
      inviteCode: inviteCode,
    );
  }

  Future<void> leaveRoom({
    required String uid,
    required String roomId,
  }) {
    return _repository.leaveRoom(
      uid: uid,
      roomId: roomId,
    );
  }
}