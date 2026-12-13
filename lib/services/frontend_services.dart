import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../state/app_controller.dart';

/// Optional platform integration. UI remains usable when a service is unavailable.
class FrontendServices {
  FrontendServices(
    this.controller, {
    required this.openRoom,
    required this.showAlert,
  });
  final AppController controller;
  final void Function(String) openRoom;
  final void Function(String, String?) showAlert;
  final subscriptions = <StreamSubscription<dynamic>>[];
  final topics = <String>{};
  String? activeUid;
  bool closed = false;
  StreamSubscription<dynamic>? rooms;
  Future<void> start() async {
    controller.addListener(sync);
    try {
      final config = FirebaseRemoteConfig.instance;
      await config.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 5),
          minimumFetchInterval: const Duration(minutes: 1),
        ),
      );
      await config.setDefaults({
        'recommendations_enabled': true,
        'seasonal_theme': false,
      });
      void apply() {
        if (!closed) {
          controller.featureFlags(
            config.getBool('recommendations_enabled'),
            config.getBool('seasonal_theme'),
          );
        }
      }

      await config.fetchAndActivate();
      apply();
      subscriptions.add(
        config.onConfigUpdated.listen((_) async {
          await config.activate();
          apply();
        }, onError: (Object _) {}),
      );
    } catch (_) {
      /* Defaults keep the normal theme and suggestions available. */
    }
    if (closed) return;
    try {
      subscriptions.add(
        FirebaseMessaging.onMessage.listen((m) {
          final roomId = m.data['roomId'];
          showAlert(m.notification?.body ?? 'New room activity', roomId);
        }),
      );
      subscriptions.add(
        FirebaseMessaging.onMessageOpenedApp.listen((m) {
          final id = m.data['roomId'];
          if (id != null) openRoom(id);
        }),
      );
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null && initial.data['roomId'] != null) {
        openRoom(initial.data['roomId']!);
      }
      subscriptions.add(
        FirebaseMessaging.instance.onRegistered.listen((token) {
          final p = controller.profile;
          if (p != null && p.notifications) {
            FirebaseFirestore.instance
                .collection('users')
                .doc(p.id)
                .collection('devices')
                .doc(token)
                .set({
                  'token': token,
                  'updatedAt': FieldValue.serverTimestamp(),
                })
                .catchError((Object _) {});
          }
        }),
      );
      sync();
    } catch (_) {
      /* Devices without push support can still use rooms and chat. */
    }
  }

  void sync() {
    if (closed) return;
    final p = controller.profile;
    final next = p != null && p.notifications ? p.id : null;
    if (next == activeUid) return;
    activeUid = next;
    rooms?.cancel();
    for (final topic in topics) {
      FirebaseMessaging.instance
          .unsubscribeFromTopic(topic)
          .catchError((Object _) {});
    }
    topics.clear();
    if (next == null) return;
    FirebaseMessaging.instance.register().catchError((Object _) {});
    rooms = controller.repository.watchRooms(next).listen((values) {
      final desired = values.map((r) => 'room_${r.id}').toSet();
      for (final old in topics.difference(desired)) {
        FirebaseMessaging.instance
            .unsubscribeFromTopic(old)
            .catchError((Object _) {});
      }
      for (final added in desired.difference(topics)) {
        FirebaseMessaging.instance
            .subscribeToTopic(added)
            .catchError((Object _) {});
      }
      topics
        ..clear()
        ..addAll(desired);
    }, onError: (Object _) {});
  }

  void dispose() {
    closed = true;
    controller.removeListener(sync);
    rooms?.cancel();
    for (final s in subscriptions) {
      s.cancel();
    }
  }
}
