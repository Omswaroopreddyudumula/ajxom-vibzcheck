import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vibzcheck/main.dart' as app;
import 'package:vibzcheck/data/firebase_repository.dart';
import 'package:vibzcheck/state/app_controller.dart';
import 'package:vibzcheck/screens/my_rooms.dart';

// Explicit opt-in: creates one synthetic account in the real project.
// The verification runner deletes that account/profile after capturing results.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('VIBZCHECK_LIVE_VERIFY');
  testWidgets(
    'live email authentication profile persistence and Remote Config toggle',
    (t) async {
      final originalError = FlutterError.onError;
      final originalPlatformError = PlatformDispatcher.instance.onError;
      await app.main();
      FlutterError.onError = originalError;
      PlatformDispatcher.instance.onError = originalPlatformError;
      await t.pumpAndSettle();
      final repo = FirebaseVibzRepository();
      await repo.signOut();
      await t.pumpAndSettle();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final email = 'vibzcheck-verify-$stamp@example.com';
      final password =
          'Aa1!${base64UrlEncode(List.generate(24, (_) => Random.secure().nextInt(256)))}';
      await repo.register('Verification Listener', email, password);
      debugPrint('VIBZ_VERIFY_UID:${repo.auth.currentUser!.uid}');
      await repo.event('sign_up', {'method': 'email', 'verification_run': 1});
      await t.pumpAndSettle();
      expect(find.text('Welcome, Verification Listener'), findsOneWidget);
      final profile = await repo.watchProfile(repo.auth.currentUser!.uid).first;
      await repo.updateProfile(
        profile.copyWith(name: 'Verified Listener', moods: ['Chill', 'Focus']),
      );
      await repo.event('profile_saved', {'verification_run': 1});
      await repo.signOut();
      await t.pumpAndSettle();
      await expectLater(
        repo.signIn(email, 'invalid-test-password'),
        throwsA(anything),
      );
      await repo.signIn(email, password);
      await repo.event('login', {'method': 'email', 'verification_run': 1});
      await t.pumpAndSettle();
      expect(find.text('Welcome, Verified Listener'), findsOneWidget);
      final current = await repo.watchProfile(repo.auth.currentUser!.uid).first;
      expect(current.moods, ['Chill', 'Focus']);
      bool seasonal() =>
          AppScope.of(t.element(find.byType(MyRoomsScreen))).seasonalTheme;
      Future<void> waitFor(bool target) async {
        final until = DateTime.now().add(const Duration(seconds: 100));
        while (seasonal() != target && DateTime.now().isBefore(until)) {
          await t.pump(const Duration(seconds: 1));
        }
        expect(seasonal(), target);
      }

      debugPrint('VIBZ_WAIT_REMOTE_TRUE');
      await waitFor(true);
      debugPrint('VIBZ_REMOTE_TRUE_OBSERVED');
      debugPrint('VIBZ_WAIT_REMOTE_FALSE');
      await waitFor(false);
      debugPrint('VIBZ_REMOTE_FALSE_OBSERVED');
      await repo.signOut();
      await t.pumpAndSettle();
    },
    skip: !enabled,
  );
}
