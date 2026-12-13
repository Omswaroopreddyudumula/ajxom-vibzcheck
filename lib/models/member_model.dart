class MemberModel {
  final String uid;
  final String displayName;
  final String roomId;
  final String role;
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
}