import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String displayName;
  final String email;

  final bool pushNotificationsEnabled;
  final bool roomActivityEnabled;
  final bool trackAddedEnabled;
  final bool trackVotedEnabled;
  final bool chatMessageEnabled;
  final List<String> preferredGenreTags;
  final DateTime createdWhen;
  final DateTime lastUpdated;

  const UserModel({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.pushNotificationsEnabled,
    required this.roomActivityEnabled,
    required this.trackAddedEnabled,
    required this.trackVotedEnabled,
    required this.chatMessageEnabled,
    required this.preferredGenreTags,
    required this.createdWhen,
    required this.lastUpdated,
  });
  factory UserModel.fromFirestore(String uid, Map<String, dynamic> data) {
    return UserModel(
      uid: uid,
      displayName: data['displayName'] as String,
      email: data['email'] as String,
      pushNotificationsEnabled:
          data['pushNotificationsEnabled'] as bool? ?? true,
      roomActivityEnabled: data['roomActivityEnabled'] as bool? ?? true,
      trackAddedEnabled: data['trackAddedEnabled'] as bool? ?? true,
      trackVotedEnabled: data['trackVotedEnabled'] as bool? ?? true,
      chatMessageEnabled: data['chatMessageEnabled'] as bool? ?? true,
      preferredGenreTags: (data['preferredGenreTags'] as List<dynamic>? ?? [])
          .cast<String>(),
      createdWhen: (data['createdAt'] as Timestamp).toDate(),
      lastUpdated: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      'email': email,
      'pushNotificationsEnabled': pushNotificationsEnabled,
      'roomActivityEnabled': roomActivityEnabled,
      'trackAddedEnabled': trackAddedEnabled,
      'trackVotedEnabled': trackVotedEnabled,
      'chatMessageEnabled': chatMessageEnabled,
      'preferredGenreTags': preferredGenreTags,
      'createdAt': Timestamp.fromDate(createdWhen),
      'updatedAt': Timestamp.fromDate(lastUpdated),
    };
  }
}
