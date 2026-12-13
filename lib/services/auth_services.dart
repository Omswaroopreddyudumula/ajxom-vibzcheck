import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// A.J.'s authentication service shared by the provider and repository adapter.
class AuthService {
  AuthService({FirebaseAuth? firebaseAuth, GoogleSignIn? googleSignIn})
    : _auth = firebaseAuth ?? FirebaseAuth.instance,
      _google = googleSignIn ?? GoogleSignIn.instance;
  final FirebaseAuth _auth;
  final GoogleSignIn _google;
  static Future<void>? _googleInitialization;
  Future<UserCredential> register({
    required String email,
    required String password,
  }) => _auth.createUserWithEmailAndPassword(
    email: email.trim(),
    password: password,
  );
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  Future<UserCredential> signInWithGoogle() async {
    if (kIsWeb) return _auth.signInWithPopup(GoogleAuthProvider());
    final initialization = _googleInitialization ??= _google.initialize();
    try {
      await initialization;
    } catch (_) {
      _googleInitialization = null;
      rethrow;
    }
    final user = await _google.authenticate();
    return _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: user.authentication.idToken),
    );
  }

  Future<void> signOut() async {
    try {
      if (!kIsWeb && _googleInitialization != null) {
        await _googleInitialization;
        await _google.signOut();
      }
    } finally {
      await _auth.signOut();
    }
  }
}

// Keep the existing entry points compatible with injected emulator Auth clients.
Future<UserCredential> register(
  String email,
  String password, {
  FirebaseAuth? auth,
}) =>
    AuthService(firebaseAuth: auth).register(email: email, password: password);
Future<UserCredential> signIn(
  String email,
  String password, {
  FirebaseAuth? auth,
}) => AuthService(firebaseAuth: auth).signIn(email: email, password: password);
Future<void> signOut({FirebaseAuth? auth}) =>
    AuthService(firebaseAuth: auth).signOut();
