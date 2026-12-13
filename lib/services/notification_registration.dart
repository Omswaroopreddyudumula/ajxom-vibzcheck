import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The current Messaging SDK registers a Firebase Installation ID (FID), not a
/// legacy token. Bind it to one opted-in account and detach before sign-out.
class NotificationRegistration {
  static final _preferences = SharedPreferencesAsync();
  static Future<void> bind(FirebaseFirestore db, String uid, String fid) async {
    await _preferences.setString('vibzcheck_fcm_uid', uid);
    await _preferences.setString('vibzcheck_fcm_fid', fid);
    await db.collection('users').doc(uid).collection('devices').doc(fid).set({
      'fid': fid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> detach(FirebaseFirestore db, String uid) async {
    final bound = await _preferences.getString('vibzcheck_fcm_uid');
    final fid = await _preferences.getString('vibzcheck_fcm_fid');
    if (bound != uid || fid == null) return;
    try {
      await db
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(fid)
          .delete()
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      /* The queued removal may complete when connectivity returns. */
    }
    try {
      await FirebaseMessaging.instance.unregister().timeout(
        const Duration(seconds: 5),
      );
    } catch (_) {}
    await _preferences.remove('vibzcheck_fcm_uid');
    await _preferences.remove('vibzcheck_fcm_fid');
  }
}
