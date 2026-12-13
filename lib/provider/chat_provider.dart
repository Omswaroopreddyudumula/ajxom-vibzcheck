import 'package:flutter/foundation.dart';
import '../models/chat_model.dart';
import '../repositories/chat_repository.dart';

class ChatProvider extends ChangeNotifier {
  final ChatRepo _repository;

  List<ChatModel> _messages = [];
  bool _isLoading = false;
  String? _error;

  ChatProvider(this._repository);

  List<ChatModel> get messages => _messages;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void listenToMessages(String roomId) {
    _isLoading = true;
    notifyListeners();

    _repository.watchMessages(roomId).listen(
      (messages) {
        _messages = messages;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (error) {
        _error = error.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  Future<void> sendText({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String text,
  }) {
    return _repository.sendTextMessage(
      roomId: roomId,
      senderUid: senderUid,
      displayName: displayName,
      text: text,
    );
  }

  Future<void> sendTrackAdded({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String trackName,
    required String spotifyTrackId,
  }) {
    return _repository.sendTrackAddedMessage(
      roomId: roomId,
      senderUid: senderUid,
      displayName: displayName,
      trackName: trackName,
      spotifyTrackId: spotifyTrackId,
    );
  }

  Future<void> sendTrackVoted({
    required String roomId,
    required String senderUid,
    required String? displayName,
    required String trackName,
    required String spotifyTrackId,
  }) {
    return _repository.sendTrackVotedMessage(
      roomId: roomId,
      senderUid: senderUid,
      displayName: displayName,
      trackName: trackName,
      spotifyTrackId: spotifyTrackId,
    );
  }
}