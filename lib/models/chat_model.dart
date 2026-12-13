class ChatModel {
  final String roomId;
  final String messageId;
  final String senderuId;
  final String? displayName;
  final String messageType;
  final String text;
  final String? relSpotifyTrackId;
  final DateTime sentAt;

  const ChatModel({
    required this.roomId,
    required this.messageId,
    required this.senderuId,
    required this.displayName,
    required this.messageType,
    required this.text,
    this.relSpotifyTrackId,
    required this.sentAt,
  });

}