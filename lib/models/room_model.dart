import 'package:cloud_firestore/cloud_firestore.dart';

class RoomModel{
  final String roomId;
  final String roomName;
  final String ownerId;
  final String inviteCode;
  final bool isPublic;
  final String? coverImageURL;
  final int memberNumber;
  final int trackCount;
  final DateTime createdWhen;



  const RoomModel({
    required this.roomId,
    required this.roomName,
    required this.ownerId,
    required this.inviteCode,
    required this.isPublic,
    required this.coverImageURL,
    required this.memberNumber,
    required this.trackCount,
    required this.createdWhen,

  });
  factory RoomModel.fromFirestore(
    String roomId,
    Map<String, dynamic> data,
  ) {
    return RoomModel(
      roomId: roomId,
      roomName: data['roomName'] as String,
      ownerId: data['ownerId'] as String,
      inviteCode: data['inviteCode'] as String,
      isPublic: data['isPublic'] as bool,
      coverImageURL: data['coverImageUrl'] as String?,
      memberNumber: data['memberCount'] as int,
      trackCount: data['trackCount'] as int,
      createdWhen: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'roomName': roomName,
      'ownerId': ownerId,
      'inviteCode': inviteCode,
      'isPublic': isPublic,
      'coverImageUrl': coverImageURL,
      'memberNumber': memberNumber,
      'trackCount': trackCount,
      'createdAt': Timestamp.fromDate(createdWhen),
    };
  }
}