import 'package:cloud_firestore/cloud_firestore.dart';

enum Roles { owner, member }

class MemberModel {
  final String uid;
  final String displayName;
  final String roomId;
  final Roles role;
  final DateTime joinedWhen;
  final bool isActive;

  const MemberModel({
    required this.uid,
    required this.displayName,
    required this.roomId,
    required this.role,
    required this.joinedWhen,
    required this.isActive,
  });
  factory MemberModel.fromFirestore(
    String uid,
    String roomId,
    Map<String, dynamic> data,
  ) {
    return MemberModel(
      uid: uid,
      roomId: roomId,
      displayName: data['displayName'] as String,
      role: Roles.values.firstWhere(
        (role) => role.name == data['role'],
        orElse: () => Roles.member,
      ),
      joinedWhen: (data['joinedAt'] as Timestamp).toDate(),
      isActive: data['isActive'] as bool,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'role': role.name,
      'joinedAt': Timestamp.fromDate(joinedWhen),
      'isActive': isActive,
    };
  }
}
