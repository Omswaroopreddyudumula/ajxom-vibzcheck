import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/member_model.dart';
import '../models/room_model.dart';

class RoomRepo {
  final FirebaseFirestore _firestore;

  RoomRepo(this._firestore);

  CollectionReference<Map<String, dynamic>> get _rooms => _firestore.collection('rooms');
  CollectionReference<Map<String, dynamic>> get _roomMembers => _firestore.collection('roomMembers');
  CollectionReference<Map<String, dynamic>> get _userRooms => _firestore.collection('userRooms');

  Future<String> createRoom({
    required String ownerUid,
    required String roomName,
    required bool isPublic,
  }) async {
    final roomReference = _rooms.doc();
    final inviteCode = _generateInviteCode();
    final now = DateTime.now();
    final batch = _firestore.batch();

    batch.set(roomReference, {
      'roomName': roomName,
      'ownerId': ownerUid,
      'inviteCode': inviteCode,
      'isPublic': isPublic,
      'coverImageUrl': null,
      'memberCount': 1,
      'trackCount': 0,
      'createdAt': Timestamp.fromDate(now),
    });

    batch.set(
      _roomMembers.doc(roomReference.id).collection('members').doc(ownerUid),
      {
        'displayName': null,
        'role': 'owner',
        'joinedAt': Timestamp.fromDate(now),
        'isActive': true,
      },
    );

    batch.set(
      _userRooms.doc(ownerUid).collection('rooms').doc(roomReference.id),
      {
        'roomId': roomReference.id,
        'joinedWhen': Timestamp.fromDate(now),
      },
    );

    await batch.commit();

    return roomReference.id;
  }

  Future<void> joinRoomByInviteCode({
    required String uid,
    required String inviteCode,
  }) async {
    final roomQuery = await _rooms.where('inviteCode', isEqualTo: inviteCode).limit(1).get();
    if (roomQuery.docs.isEmpty) {
      throw Exception('No room found for that invite code.');
    }

    final roomDocument = roomQuery.docs.first;
    final roomId = roomDocument.id;
    final now = DateTime.now();

    final memberReference = _roomMembers
        .doc(roomId)
        .collection('members')
        .doc(uid);

    final existingMember = await memberReference.get();

    if (existingMember.exists) {
      final existingData = existingMember.data();

      final wasInactive =
          existingMember.exists &&
          (existingData?['isActive'] as bool? ?? false) == false;

      if (existingMember.exists) {
        final batch = _firestore.batch();

        batch.update(memberReference, {
          'isActive': true,
        });

        if (wasInactive) {
          batch.update(roomDocument.reference, {
            'memberCount': FieldValue.increment(1),
          });
        }

        await batch.commit();
        return;
      }
    }

    final batch = _firestore.batch();

    batch.set(memberReference, {
      'displayName': null,
      'role': 'member',
      'joinedAt': Timestamp.fromDate(now),
      'isActive': true,
    });

    batch.set(
      _userRooms
          .doc(uid)
          .collection('rooms')
          .doc(roomId),
      {
        'roomId': roomId,
        'joinedAt': Timestamp.fromDate(now),
      },
    );

    batch.update(roomDocument.reference, {
      'memberCount': FieldValue.increment(1),
    });

    await batch.commit();
  }

  Future<void> leaveRoom({
    required String uid,
    required String roomId,
  }) async {
    final memberReference = _roomMembers
        .doc(roomId)
        .collection('members')
        .doc(uid);

    final userRoomReference = _userRooms
        .doc(uid)
        .collection('rooms')
        .doc(roomId);

    final roomReference = _rooms.doc(roomId);

    final batch = _firestore.batch();

    batch.update(memberReference, {
      'isActive': false,
    });

    batch.delete(userRoomReference);

    batch.update(roomReference, {
      'memberCount': FieldValue.increment(-1),
    });

    await batch.commit();
  }

  Stream<List<RoomModel>> watchRoomsForUser(String uid) {
    return _userRooms
        .doc(uid)
        .collection('rooms')
        .snapshots()
        .asyncMap((membershipSnapshot) async {
      final roomIds =
          membershipSnapshot.docs.map((doc) => doc.id).toList();

      if (roomIds.isEmpty) {
        return <RoomModel>[];
      }

      final roomSnapshots = await Future.wait(
        roomIds.map(
          (roomId) => _rooms.doc(roomId).get(),
        ),
      );

      return roomSnapshots
          .where((snapshot) => snapshot.exists)
          .map((snapshot) {
        return RoomModel.fromFirestore(
          snapshot.id,
          snapshot.data()!,
        );
      }).toList();
    });
  }

  Stream<RoomModel?> watchRoom(String roomId) {
    return _rooms.doc(roomId).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return RoomModel.fromFirestore(
        snapshot.id,
        snapshot.data()!,
      );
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

      return MemberModel.fromFirestore(
        uid,
        roomId,
        snapshot.data()!,
      );
    });
  }

  String _generateInviteCode() {
    const characters =
        'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    final random = Random.secure();

    return List.generate(
      6,
      (_) => characters[random.nextInt(characters.length)],
    ).join();
  }
}
