import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/member_model.dart';
import '../models/room_model.dart';
import '../repositories/room_repo.dart';

class RoomProvider extends ChangeNotifier {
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

  final RoomRepo _repository;

  List<RoomModel> _rooms = [];
  RoomModel? _selectedRoom;
  MemberModel? _membership;

  bool _isLoading = false;
  String? _error;

  RoomProvider(this._repository);

  List<RoomModel> get rooms => _rooms;
  RoomModel? get selectedRoom => _selectedRoom;
  MemberModel? get membership => _membership;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void listenToMyRooms(String uid) {
    _isLoading = true;
    notifyListeners();
    _subscriptions.add(
      _repository
          .watchRoomsForUser(uid)
          .listen(
            (rooms) {
              _rooms = rooms;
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

  void listenToRoom(String roomId) {
    _subscriptions.add(
      _repository.watchRoom(roomId).listen((room) {
        _selectedRoom = room;
        notifyListeners();
      }),
    );
  }

  void listenToMembership({required String roomId, required String uid}) {
    _subscriptions.add(
      _repository.watchMembership(roomId: roomId, uid: uid).listen((
        membership,
      ) {
        _membership = membership;
        notifyListeners();
      }),
    );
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

  Future<void> joinRoom({required String uid, required String inviteCode}) {
    return _repository.joinRoomByInviteCode(uid: uid, inviteCode: inviteCode);
  }

  Future<void> leaveRoom({required String uid, required String roomId}) {
    return _repository.leaveRoom(uid: uid, roomId: roomId);
  }
}
