import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatMsgType { text, trackAdded, trackVoted, trackPlayed, memberJoined }

class ChatModel {
  final String roomId;
  final String messageId;
  final String senderuId;
  final String? displayName;
  final ChatMsgType messageType;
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
    required this.relSpotifyTrackId,
    required this.sentAt,
  });
  factory ChatModel.fromFirestore(
    String roomId,
    String messageId,
    Map<String, dynamic> data,
  ) {
    return ChatModel(
      roomId: roomId,
      messageId: messageId,
      senderuId: data['senderUid'] as String,
      displayName: data['displayName'] as String?,
      messageType: ChatMsgType.values.firstWhere(
        (type) => type.name == data['messageType'],
        orElse: () => ChatMsgType.text,
      ),
      text: data['text'] as String,
      relSpotifyTrackId: data['relatedSpotifyTrackId'] as String?,
      sentAt: (data['sentAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'senderUid': senderuId,
      'displayName': displayName,
      'messageType': messageType.name,
      'text': text,
      'relatedSpotifyTrackId': relSpotifyTrackId,
      'sentAt': Timestamp.fromDate(sentAt),
    };
  }
}
