import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/services/auth_services.dart';

class TestCredential extends Fake implements UserCredential {}

class TestAuth extends Fake implements FirebaseAuth {
  String? email;
  String? password;
  int signOutCount = 0;
  final credential = TestCredential();
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    this.email = email;
    this.password = password;
    return credential;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    this.email = email;
    this.password = password;
    return credential;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
  }
}

void main() {
  test(
    'A.J. AuthService registration uses injected Auth and trims email only',
    () async {
      final auth = TestAuth();
      final service = AuthService(firebaseAuth: auth);
      expect(
        await service.register(
          email: ' demo@example.test ',
          password: ' pass ',
        ),
        same(auth.credential),
      );
      expect(auth.email, 'demo@example.test');
      expect(auth.password, ' pass ');
    },
  );
  test(
    'legacy signIn remains compatible with the repository adapter',
    () async {
      final auth = TestAuth();
      expect(
        await signIn(' demo@example.test ', 'password', auth: auth),
        same(auth.credential),
      );
      expect(auth.email, 'demo@example.test');
    },
  );
  test(
    'email-only signOut does not require initialized Google sign-in',
    () async {
      final auth = TestAuth();
      await signOut(auth: auth);
      expect(auth.signOutCount, 1);
    },
  );
}
