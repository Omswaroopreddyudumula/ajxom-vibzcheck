import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/repository.dart';

class AppController extends ChangeNotifier {
  AppController(this.repository) {
    _auth = repository.session.listen(
      _session,
      onError: (Object e) {
        error = 'Could not restore your session. Please try again.';
        ready = true;
        notifyListeners();
      },
    );
  }
  final VibzRepository repository;
  ListenerProfile? profile;
  bool ready = false;
  bool recommendationsEnabled = true, seasonalTheme = false;
  void featureFlags(bool recommendations, bool seasonal) {
    recommendationsEnabled = recommendations;
    seasonalTheme = seasonal;
    if (!_closed) notifyListeners();
  }

  String? error;
  late StreamSubscription<ListenerProfile?> _auth;
  StreamSubscription<ListenerProfile>? _profile;
  String? _uid;
  bool _closed = false;
  void _session(ListenerProfile? value) {
    if (_closed) return;
    ready = true;
    error = null;
    if (value?.id != _uid) {
      _profile?.cancel();
      _uid = value?.id;
      profile = value;
      if (value != null) {
        _profile = repository
            .watchProfile(value.id)
            .listen(
              (p) {
                if (!_closed) {
                  profile = p;
                  notifyListeners();
                }
              },
              onError: (Object e) {
                if (!_closed) {
                  error =
                      'Profile could not be loaded. Try again from Settings.';
                  notifyListeners();
                }
              },
            );
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _auth.cancel();
    _profile?.cancel();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);
  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
