class RoomModel{
  final String roomId;
  final String roomName;
  final String ownerId;
  final String inviteCode;
  final bool isPublic;
  final String? coverImage;
  final List<String> memberIds;
  final int memberNumber;
  final int trackCount;
  final DateTime createdWhen;



  const RoomModel({
    required this.roomId,
    required this.roomName,
    required this.ownerId,
    required this.inviteCode,
    required this.isPublic,
    required this.coverImage,
    required this.memberIds,
    required this.memberNumber,
    required this.trackCount,
    required this.createdWhen,

  });
}