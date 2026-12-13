import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:vibzcheck/main.dart' as app;
import 'package:vibzcheck/data/firebase_repository.dart';
import 'package:vibzcheck/screens/room_screen.dart';

// Explicit live opt-in. A host runner seeds a clearly synthetic member-only
// room, sends a real FCM topic notification and removes all test data afterward.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('VIBZCHECK_LIVE_VERIFY');
  testWidgets(
    'real FCM topic delivery shows an alert and opens its authorized room',
    (t) async {
      final error = FlutterError.onError,
          platformError = PlatformDispatcher.instance.onError;
      await app.main();
      FlutterError.onError = error;
      PlatformDispatcher.instance.onError = platformError;
      await t.pumpAndSettle();
      final repo = FirebaseVibzRepository();
      await repo.signOut();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final password =
          'Aa1!${base64UrlEncode(List.generate(24, (_) => Random.secure().nextInt(256)))}';
      await repo.register(
        'Push Verification',
        'vibzcheck-verify-$stamp@example.com',
        password,
      );
      final uid = repo.auth.currentUser!.uid, roomId = 'verificationroom$stamp';
      debugPrint('VIBZ_VERIFY_UID:$uid');
      debugPrint('VIBZ_FIXTURE_ROOM:$roomId');
      final profile = await repo.watchProfile(uid).first;
      await repo.updateProfile(profile.copyWith(notifications: true));
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      expect(permission.authorizationStatus, AuthorizationStatus.authorized);
      final registration = messaging.onRegistered.first.timeout(
        const Duration(seconds: 60),
      );
      await messaging.register();
      await registration;
      final received = Completer<RemoteMessage>();
      final sub = FirebaseMessaging.onMessage.listen((m) {
        if (m.data['roomId'] == roomId && !received.isCompleted) {
          received.complete(m);
        }
      });
      try {
        await messaging.subscribeToTopic('room_$roomId');
        debugPrint('VIBZ_PUSH_READY:$roomId');
        final notice = await received.future.timeout(
          const Duration(seconds: 90),
        );
        expect(notice.notification?.body, 'Controlled Firebase notification');
        final until = DateTime.now().add(const Duration(seconds: 15));
        while (find
                .text('Controlled Firebase notification')
                .evaluate()
                .isEmpty &&
            DateTime.now().isBefore(until)) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(find.text('Controlled Firebase notification'), findsOneWidget);
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text('Open room').hitTestable(), findsOneWidget);
        await t.tap(find.text('Open room').hitTestable());
        await t.pumpAndSettle();
        final roomUntil = DateTime.now().add(const Duration(seconds: 20));
        while (find.text('Verification notification room').evaluate().isEmpty &&
            DateTime.now().isBefore(roomUntil)) {
          await t.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(RoomScreen), findsOneWidget);
        expect(find.text('Verification notification room'), findsOneWidget);
        debugPrint('VIBZ_PUSH_ROOM_OPENED');
      } finally {
        await messaging.unsubscribeFromTopic('room_$roomId');
        await sub.cancel();
        await repo.signOut();
      }
    },
    skip: !enabled,
  );
}
