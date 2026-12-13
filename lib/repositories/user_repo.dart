import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserRepo {
  final FirebaseFirestore _firestore;

  UserRepo(this._firestore);

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  Stream<UserModel?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return UserModel.fromFirestore(snapshot.id, snapshot.data()!);
    });
  }

  Future<void> createOrUpdateUser({
    required String uid,
    required String displayName,
    required String email,
  }) async {
    final now = DateTime.now();

    await _users.doc(uid).set({
      'displayName': displayName,
      'email': email,
      'pushNotificationsEnabled': false,
      'darkMode': false,
      'roomActivityEnabled': true,
      'trackAddedEnabled': true,
      'trackVotedEnabled': true,
      'chatMessageEnabled': true,
      'preferredGenreTags': <String>[],
      'createdAt': Timestamp.fromDate(now),
      'updatedAt': Timestamp.fromDate(now),
    }, SetOptions(merge: true));
  }

  Future<void> updateDisplayName({
    required String uid,
    required String displayName,
  }) async {
    await _users.doc(uid).update({
      'displayName': displayName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateNotificationSettings({
    required String uid,
    required bool pushNotificationsEnabled,
    required bool roomActivityEnabled,
    required bool trackAddedEnabled,
    required bool trackVotedEnabled,
    required bool chatMessageEnabled,
  }) async {
    await _users.doc(uid).update({
      'pushNotificationsEnabled': pushNotificationsEnabled,
      'roomActivityEnabled': roomActivityEnabled,
      'trackAddedEnabled': trackAddedEnabled,
      'trackVotedEnabled': trackVotedEnabled,
      'chatMessageEnabled': chatMessageEnabled,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updatePreferredGenreTags({
    required String uid,
    required List<String> preferredGenreTags,
  }) async {
    await _users.doc(uid).update({
      'preferredGenreTags': preferredGenreTags,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
