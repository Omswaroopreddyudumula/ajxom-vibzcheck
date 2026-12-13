import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibzcheck/firebase_options.dart';

/// Dedicated verification entry point; the normal application never calls this.
/// Requires an explicit build flag, and crashes only once per chosen run id.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  const allowed = bool.fromEnvironment('VIBZCHECK_ALLOW_TEST_CRASH');
  const runId = String.fromEnvironment(
    'VIBZCHECK_CRASH_RUN',
    defaultValue: 'verification-1',
  );
  final preferences = SharedPreferencesAsync();
  final prior = await preferences.getString('vibzcheck_crash_probe_run');
  final crash = FirebaseCrashlytics.instance;
  await crash.setCrashlyticsCollectionEnabled(true);
  runApp(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Text(
              !allowed
                  ? 'Crash probe disabled'
                  : prior == runId
                  ? 'Verification crash recorded locally. Uploading report.'
                  : 'Controlled Crashlytics verification build',
            ),
          ),
        ),
      ),
    ),
  );
  if (!allowed) return;
  if (prior == runId) {
    await crash.sendUnsentReports();
    return;
  }
  await preferences.setString('vibzcheck_crash_probe_run', runId);
  await crash.setCustomKey('verification_run', runId);
  await crash.log(
    'Controlled Vibzcheck Crashlytics verification. Synthetic test state only.',
  );
  Timer(const Duration(seconds: 4), () => crash.crash());
}
