import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:vibzcheck/main.dart' as app;
import 'package:vibzcheck/data/firebase_repository.dart';
import 'package:vibzcheck/domain/models.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real emulator auth room queue voting offline chat and persistence',
    (t) async {
      await app.main();
      await t.pumpAndSettle();
      final firebase = Firebase.app('vibzcheck-emulator');
      final repo = FirebaseVibzRepository(app: firebase);
      final stamp = DateTime.now().microsecondsSinceEpoch;
      await repo.register(
        'Integration Owner',
        'owner$stamp@example.test',
        'Test-only-Password1!',
      );
      await t.pumpAndSettle();
      expect(find.text('Welcome, Integration Owner'), findsOneWidget);
      final roomId = await repo.createRoom('Device integration $stamp', [
        'Focus',
      ]);
      final code = await repo.inviteCode(roomId);
      final second = await Firebase.initializeApp(
        name: 'member-$stamp',
        options: firebase.options,
      );
      final auth2 = FirebaseAuth.instanceFor(app: second);
      await auth2.useAuthEmulator('10.0.2.2', 9198);
      await auth2.createUserWithEmailAndPassword(
        email: 'member$stamp@example.test',
        password: 'Test-only-Password1!',
      );
      final functions2 = FirebaseFunctions.instanceFor(app: second)
        ..useFunctionsEmulator('10.0.2.2', 5101);
      final joined = await functions2.httpsCallable('joinRoom').call({
        'inviteCode': code,
      });
      expect(joined.data['roomId'], roomId);
      await repo.addTrack(
        roomId,
        MusicTrack(
          id: 'integrationTrack1',
          title: 'Synthetic emulator track',
          artist: 'Integration Artist',
          addedAt: DateTime.now(),
        ),
      );
      await repo.setVote(roomId, 'integrationTrack1', true);
      await functions2.httpsCallable('setTrackVote').call({
        'roomId': roomId,
        'trackId': 'integrationTrack1',
        'selected': true,
      });
      final song = await repo.db
          .doc('rooms/$roomId/songs/integrationTrack1')
          .get();
      expect(song.data()!['voteCount'], 2);
      await t.pumpAndSettle();
      final room = find.text('Device integration $stamp');
      await t.ensureVisible(room);
      await t.pumpAndSettle();
      await t.tap(room);
      await t.pumpAndSettle();
      expect(find.text('Synthetic emulator track'), findsOneWidget);
      expect(find.text('2 votes'), findsOneWidget);
      double progress = 0;
      final avatar = await repo.uploadAvatar(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j9ioAAAAASUVORK5CYII=',
        ),
        'image/png',
        (value) => progress = value,
      );
      expect(avatar, isNotEmpty);
      expect(progress, 1);
      expect(
        (await repo.watchProfile(repo.auth.currentUser!.uid).first).photoUrl,
        avatar,
      );
      // Load the member-only message stream before taking Firestore offline.
      await repo.watchMessages(roomId).first;
      await repo.db.disableNetwork();
      await repo.sendMessage(
        roomId,
        'Offline integration message',
        'offline-$stamp',
      );
      final local = await repo
          .watchMessages(roomId)
          .firstWhere(
            (messages) => messages.any((m) => m.id == 'offline-$stamp'),
          );
      expect(local.firstWhere((m) => m.id == 'offline-$stamp').pending, true);
      await repo.db.enableNetwork();
      await repo.db.waitForPendingWrites();
      final stored = await repo.db
          .doc('rooms/$roomId/messages/offline-$stamp')
          .get(const GetOptions(source: Source.server));
      expect(stored.data()!['text'], 'Offline integration message');
      await repo.updateProfile(
        ListenerProfile(
          id: repo.auth.currentUser!.uid,
          name: 'Saved Owner',
          moods: ['Focus'],
          darkMode: true,
        ),
      );
      await repo.signOut();
      await t.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      await repo.signIn('owner$stamp@example.test', 'Test-only-Password1!');
      await t.pumpAndSettle();
      expect(find.text('Welcome, Saved Owner'), findsOneWidget);
      expect(
        (await repo.watchRooms(repo.auth.currentUser!.uid).first).any(
          (r) => r.id == roomId,
        ),
        true,
      );
      await auth2.signOut();
      await second.delete();
    },
  );
}
