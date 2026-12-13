import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_model.dart';

class ChatRepo {
  final FirebaseFirestore _firestore;

  ChatRepo(this._firestore);

  CollectionReference<Map<String, dynamic>> messages(
    String roomId,
  ) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('messages');
  }

  Stream<List<ChatModel>> watchMessages(String roomId) {
    return messages(roomId)
        .orderBy('sentAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((document) {
        return ChatModel.fromFirestore(
          roomId,
          document.id,
          document.data(),
        );
      }).toList();
    });
  }

  Future<void> sendTextMessage({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String text,
  }) async {
    await messages(roomId).add({
      'senderUid': senderUid,
      'displayName': displayName,
      'messageType': 'text',
      'text': text,
      'relatedSpotifyTrackId': null,
      'sentAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendTrackAddedMessage({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String trackName,
    required String spotifyTrackId,
  }) async {
    await messages(roomId).add({
      'senderUid': senderUid,
      'displayName': displayName,
      'messageType': 'track_added',
      'text': '$displayName added "$trackName"',
      'relatedSpotifyTrackId': spotifyTrackId,
      'sentAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendTrackVotedMessage({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String trackName,
    required String spotifyTrackId,
  }) async {
    await messages(roomId).add({
      'senderUid': senderUid,
      'displayName': displayName,
      'messageType': 'track_voted',
      'text':'$displayName voted for "$trackName"',
      'relatedSpotifyTrackId': spotifyTrackId,
      'sentAt': FieldValue.serverTimestamp(),
    });
  }
}