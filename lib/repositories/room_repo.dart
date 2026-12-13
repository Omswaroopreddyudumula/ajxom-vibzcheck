import 'package:cloud_functions/cloud_functions.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/member_model.dart';
import '../models/room_model.dart';

class RoomRepo {
  final FirebaseFirestore _firestore;

  RoomRepo(this._firestore);

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _firestore.collection('rooms');
  CollectionReference<Map<String, dynamic>> get _roomMembers =>
      _firestore.collection('roomMembers');
  CollectionReference<Map<String, dynamic>> get _userRooms =>
      _firestore.collection('userRooms');

  Future<String> createRoom({
    required String ownerUid,
    required String roomName,
    required bool isPublic,
  }) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('createRoom')
        .call({'name': roomName, 'tags': <String>[]});
    return result.data['roomId'] as String;
  }

  Future<void> joinRoomByInviteCode({
    required String uid,
    required String inviteCode,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('joinRoom').call({
      'inviteCode': inviteCode,
    });
  }

  Future<void> leaveRoom({required String uid, required String roomId}) async {
    await FirebaseFunctions.instance.httpsCallable('leaveRoom').call({
      'roomId': roomId,
    });
  }

  Stream<List<RoomModel>> watchRoomsForUser(String uid) {
    return _userRooms.doc(uid).collection('rooms').snapshots().asyncMap((
      membershipSnapshot,
    ) async {
      final roomIds = membershipSnapshot.docs.map((doc) => doc.id).toList();

      if (roomIds.isEmpty) {
        return <RoomModel>[];
      }

      final roomSnapshots = await Future.wait(
        roomIds.map((roomId) => _rooms.doc(roomId).get()),
      );

      return roomSnapshots.where((snapshot) => snapshot.exists).map((snapshot) {
        return RoomModel.fromFirestore(snapshot.id, snapshot.data()!);
      }).toList();
    });
  }

  Stream<RoomModel?> watchRoom(String roomId) {
    return _rooms.doc(roomId).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return RoomModel.fromFirestore(snapshot.id, snapshot.data()!);
    });
  }

  Stream<MemberModel?> watchMembership({
    required String roomId,
    required String uid,
  }) {
    return _roomMembers
        .doc(roomId)
        .collection('members')
        .doc(uid)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists || snapshot.data() == null) {
            return null;
          }

          return MemberModel.fromFirestore(uid, roomId, snapshot.data()!);
        });
  }
}
