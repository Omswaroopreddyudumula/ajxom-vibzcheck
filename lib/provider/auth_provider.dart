import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_services.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authService);
  final AuthService _authService;
  bool _isLoading = false, _disposed = false;
  String? _error;
  bool get isLoading => _isLoading;
  String? get error => _error;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<UserCredential?> signInWithGoogle() async {
    if (_isLoading) return null;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      return await _authService.signInWithGoogle();
    } catch (_) {
      _error = 'Google sign-in could not be completed. Please try again.';
      return null;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> signOut() => _authService.signOut();
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
