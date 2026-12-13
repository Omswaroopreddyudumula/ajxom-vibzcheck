import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/models/room_model.dart';
import 'package:vibzcheck/models/room_songs_model.dart';
import 'package:vibzcheck/models/chat_model.dart';
import 'package:vibzcheck/models/song_model.dart';

void main() {
  test('room roundtrip uses the same memberCount field as server actions', () {
    final value = RoomModel.fromFirestore('room', {
      'roomName': 'Study',
      'ownerId': 'owner',
      'inviteCode': 'ABC123',
      'isPublic': false,
      'memberCount': 2,
      'trackCount': 3,
      'createdAt': Timestamp.fromDate(DateTime.utc(2026)),
    });
    expect(value.memberNumber, 2);
    expect(value.toFirestore()['memberCount'], 2);
    expect(
      RoomModel.fromFirestore('room', value.toFirestore()).memberNumber,
      2,
    );
  });
  test('room song maps Firestore document without string or map casts', () {
    final value = RoomSongModel.fromFirestore('track', {
      'spotifyTrackId': 'track',
      'addedByUid': 'owner',
      'addedAt': Timestamp.fromDate(DateTime.utc(2026)),
    }, 'room');
    expect(value.roomId, 'room');
    expect(value.voteCount, 0);
    expect(value.playedAt, isNull);
  });
  test('pending chat server timestamp does not crash model parsing', () {
    final value = ChatModel.fromFirestore('room', 'message', {
      'senderUid': 'owner',
      'text': 'Pending',
      'sentAt': null,
      'messageType': 'text',
    });
    expect(value.text, 'Pending');
    expect(value.messageType, ChatMsgType.text);
  });
  test(
    'Spotify metadata tolerates missing preview artwork and artist lists',
    () {
      final value = SongModel.fromSpotifyjson({
        'id': 'track',
        'name': 'Song',
        'uri': 'spotify:track:track',
        'duration_ms': 30000,
      });
      expect(value.previewUrl, isNull);
      expect(value.albumArtURL, isNull);
      expect(value.artistName, isEmpty);
    },
  );
}
