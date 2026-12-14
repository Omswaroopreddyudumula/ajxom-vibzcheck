import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vibzcheck/main.dart' as app;
import 'package:vibzcheck/data/firebase_repository.dart';
import 'package:vibzcheck/screens/my_rooms.dart';
import 'package:vibzcheck/screens/room_screen.dart';

// Live opt-in creates synthetic cloud fixtures. The host verification workflow
// removes the printed account and room IDs after the test, including failures.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'live UI account profile room Spotify voting chat and session walkthrough',
    (t) async {
      final oldError = FlutterError.onError,
          oldPlatform = PlatformDispatcher.instance.onError;
      await app.main();
      FlutterError.onError = oldError;
      PlatformDispatcher.instance.onError = oldPlatform;
      final repo = FirebaseVibzRepository();
      Future<void> wait(Finder f) async {
        final end = DateTime.now().add(const Duration(seconds: 60));
        while (f.evaluate().isEmpty && DateTime.now().isBefore(end)) {
          await t.pump(const Duration(milliseconds: 300));
        }
        expect(f, findsWidgets);
      }

      Future<void> tap(Finder f) async {
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pump(const Duration(milliseconds: 500));
        await t.ensureVisible(f.last);
        await t.pump(const Duration(milliseconds: 300));
        expect(f.last.hitTestable(), findsOneWidget);
        await t.tap(f.last);
        await t.pump(const Duration(milliseconds: 500));
      }

      await repo.signOut();
      await t.pump(const Duration(milliseconds: 500));
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final email = 'vibzcheck-verify-$stamp@example.com';
      final password =
          'Aa1!${base64UrlEncode(List.generate(24, (_) => Random.secure().nextInt(256)))}';
      await tap(find.text('Create an account'));
      await t.enterText(find.byKey(const Key('auth-name')), 'UI Verification');
      await t.enterText(find.byKey(const Key('auth-email')), email);
      await t.enterText(find.byKey(const Key('auth-password')), password);
      await tap(find.byKey(const Key('auth-submit')));
      await wait(find.byType(MyRoomsScreen));
      debugPrint('VIBZ_VERIFY_UID:${repo.auth.currentUser!.uid}');
      debugPrint('PASS native UI registration');
      await tap(find.byTooltip('Profile & settings'));
      await t.enterText(
        find.byKey(const Key('profile-name')),
        'UI Verified Listener',
      );
      await tap(find.text('Dark mode'));
      expect(
        t
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Dark mode'),
            )
            .value,
        isTrue,
      );
      await tap(find.text('Save profile'));
      await wait(find.text('Profile saved.'));
      await tap(find.text('Saved previews'));
      await wait(find.text('No saved previews'));
      await t.pageBack();
      await t.pump(const Duration(milliseconds: 500));
      await t.pageBack();
      await t.pump(const Duration(milliseconds: 500));
      await wait(find.text('Welcome, UI Verified Listener'));
      debugPrint('PASS native UI profile save and downloads empty state');
      await tap(find.widgetWithText(FilledButton, 'Create room'));
      await tap(find.widgetWithText(FilledButton, 'Create room'));
      expect(find.byKey(const Key('room-form-input')), findsOneWidget);
      await t.enterText(
        find.byKey(const Key('room-form-input')),
        'UI verification $stamp',
      );
      await tap(find.widgetWithText(FilledButton, 'Create room'));
      await wait(find.byType(RoomScreen));
      final roomId = t.widget<RoomScreen>(find.byType(RoomScreen)).roomId;
      debugPrint('VIBZ_FIXTURE_ROOM:$roomId');
      final code = await repo.inviteCode(roomId);
      debugPrint('VIBZ_FIXTURE_INVITE:$code');
      await tap(find.text('Invite'));
      await wait(find.text('Invite to this room'));
      expect(find.text(code), findsOneWidget);
      await tap(find.text('Close'));
      debugPrint('PASS native UI create room validation and invitation');
      await tap(find.text('Add tracks'));
      await t.enterText(
        find.byKey(const Key('track-search')),
        'Here Comes The Sun',
      );
      await wait(find.widgetWithText(OutlinedButton, 'Add'));
      await tap(find.widgetWithText(OutlinedButton, 'Add'));
      await wait(find.text('Added'));
      final tracks = await repo
          .watchTracks(roomId)
          .firstWhere((list) => list.isNotEmpty);
      final track = tracks.first;
      debugPrint('VIBZ_FIXTURE_TRACK:${track.id}');
      expect(
        t
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Added').first,
            )
            .onPressed,
        isNull,
      );
      await t.pageBack();
      await t.pump(const Duration(milliseconds: 500));
      await wait(find.text(track.title));
      debugPrint('PASS native UI Spotify search add and duplicate prevention');
      await tap(find.widgetWithText(FilterChip, '0 votes'));
      await wait(find.widgetWithText(FilterChip, '1 vote'));
      await tap(find.widgetWithText(FilterChip, '1 vote'));
      await wait(find.widgetWithText(FilterChip, '0 votes'));
      await tap(find.text('Why these?'));
      await wait(find.text('Why these tracks?'));
      await tap(find.text('Close'));
      debugPrint('PASS native UI vote change revoke and helper explanation');
      await tap(find.text('Room chat'));
      await t.enterText(
        find.byKey(const Key('message-input')),
        'UI verification message',
      );
      await tap(find.byTooltip('Send message'));
      await wait(find.text('UI verification message'));
      expect(
        (await repo
                .watchMessages(roomId)
                .firstWhere((items) => items.isNotEmpty))
            .any((m) => m.text == 'UI verification message'),
        isTrue,
      );
      debugPrint('PASS native UI persisted chat');
      await t.pageBack();
      await t.pump(const Duration(milliseconds: 500));
      await t.pageBack();
      await t.pump(const Duration(milliseconds: 500));
      await tap(find.byTooltip('Profile & settings'));
      await tap(find.text('Sign out'));
      await tap(find.text('Confirm'));
      await wait(find.byKey(const Key('auth-email')));
      await t.enterText(find.byKey(const Key('auth-email')), email);
      await t.enterText(
        find.byKey(const Key('auth-password')),
        'Incorrect-test-password',
      );
      await tap(find.byKey(const Key('auth-submit')));
      await wait(find.text('The email or password is incorrect.'));
      debugPrint('PASS native UI invalid password rejection');
      // Avoid reopening the platform IME after a rejected sign-in.
      t
              .widget<TextFormField>(find.byKey(const Key('auth-password')))
              .controller!
              .text =
          password;
      await t.pump(const Duration(milliseconds: 300));
      await tap(find.byKey(const Key('auth-submit')));
      await wait(find.text('Welcome, UI Verified Listener'));
      await wait(find.text('UI verification $stamp'));
      debugPrint(
        'PASS native UI sign out sign in profile and room persistence',
      );
      await tap(find.text('UI verification $stamp'));
      await wait(find.byType(RoomScreen));
      await tap(find.byTooltip('Remove ${track.title}'));
      await tap(find.text('Confirm'));
      await repo.watchTracks(roomId).firstWhere((items) => items.isEmpty);
      debugPrint('PASS native UI owner track removal');
      await repo.signOut();
      await t.pump(const Duration(milliseconds: 500));
    },
    skip: !const bool.fromEnvironment('VIBZCHECK_LIVE_VERIFY'),
  );
}
