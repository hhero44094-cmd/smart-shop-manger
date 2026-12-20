import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/services/auth_service.dart';
import '../data/services/sync_service.dart';

/// Drives cloud sync: syncs right after login / app start, then every
/// 60 seconds while the app is open and a user is logged in.
class SyncProvider extends ChangeNotifier {
  SyncProvider() {
    SyncService.instance.status.addListener(_onStatusChanged);
    _authSub = AuthService.instance.authStateChanges.listen(_onAuthChanged);
    // Cover the already-logged-in app-start case even if the auth stream
    // is slow to emit its first event.
    if (AuthService.instance.isLoggedIn) {
      _startPeriodicSync();
      unawaited(SyncService.instance.syncNow());
    }
    unawaited(SyncService.instance.refreshPendingCount());
  }

  StreamSubscription<User?>? _authSub;
  Timer? _timer;

  SyncStatus get status => SyncService.instance.status.value;
  bool get isLoggedIn => AuthService.instance.isLoggedIn;
  String? get accountEmail => AuthService.instance.currentEmail;
  bool get firebaseReady => AuthService.instance.firebaseReady;

  void _onStatusChanged() => notifyListeners();

  void _onAuthChanged(User? user) {
    notifyListeners();
    if (user != null) {
      _startPeriodicSync();
      unawaited(SyncService.instance.syncNow());
    } else {
      _timer?.cancel();
      _timer = null;
      unawaited(SyncService.instance.refreshPendingCount());
    }
  }

  void _startPeriodicSync() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(SyncService.instance.syncNow());
    });
  }

  Future<void> syncNow() => SyncService.instance.syncNow();

  @override
  void dispose() {
    _timer?.cancel();
    _authSub?.cancel();
    SyncService.instance.status.removeListener(_onStatusChanged);
    super.dispose();
  }
}
