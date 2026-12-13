import 'dart:typed_data';

import 'models.dart';

/// Client boundary shared by the frontend and A.J.'s Firebase implementation.
abstract class VibzRepository {
  bool get isDemo => false;
  Stream<ListenerProfile?> get session;
  Future<void> signIn(String email, String password);
  Future<void> register(String name, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> signOut();
  Stream<ListenerProfile> watchProfile(String uid);
  Stream<List<MusicRoom>> watchRooms(String uid);
  Stream<MusicRoom?> watchRoom(String roomId);
  Future<String> createRoom(String name, List<String> tags);
  Future<String> joinRoom(String code);
  Future<String> inviteCode(String roomId);
  Future<void> leaveRoom(String roomId);
  Future<void> removeMember(String roomId, String uid);
  Stream<List<MusicTrack>> watchTracks(String roomId);
  Future<List<MusicTrack>> searchTracks(String query);
  Future<void> addTrack(String roomId, MusicTrack track);
  Future<void> removeTrack(String roomId, String trackId);
  Future<void> setVote(String roomId, String trackId, bool selected);
  Future<void> recordListen(String roomId, String trackId);
  Stream<List<RoomMessage>> watchMessages(String roomId);
  Future<void> sendMessage(String roomId, String text, String requestId);
  Future<void> updateProfile(ListenerProfile profile);
  Future<String> uploadAvatar(
    Uint8List bytes,
    String mimeType,
    void Function(double) progress,
  );
  Future<void> event(String name, [Map<String, Object> parameters = const {}]);
}
