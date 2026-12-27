import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../data/services/auth_service.dart';
import '../data/services/sync_service.dart';

/// Drives realtime cloud sync, the way professional shop apps do it:
///
/// - Other phones' changes: listen to the one "bell" document in
///   Firestore. When another phone pushes, the bell rings and this
///   phone pulls immediately. No 1-minute polling.
/// - This phone's changes: watch the local sync queue (a cheap local
///   database check, no cloud quota) and push as soon as an entry is
///   saved.
/// - Safety nets: sync on login, on app resume, and every 15 minutes
///   in case a listener ever dies silently.
class SyncProvider extends ChangeNotifier with WidgetsBindingObserver {
  SyncProvider() {
    WidgetsBinding.instance.addObserver(this);
    SyncService.instance.status.addListener(_onStatusChanged);
    _authSub = AuthService.instance.authStateChanges.listen(_onAuthChanged);
    // Cover the already-logged-in app-start case even if the auth stream
    // is slow to emit its first event.
    final user = AuthService.instance.currentUser;
    if (user != null) {
      _startRealtime(user.uid);
      unawaited(SyncService.instance.syncNow());
    }
    unawaited(SyncService.instance.refreshPendingCount());
  }

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _bellSub;
  Timer? _queueTimer;
  Timer? _safetyTimer;
  Timer? _debounce;
  String? _listeningUid;
  int _lastBellMs = 0;
  DateTime _lastPushAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  SyncStatus get status => SyncService.instance.status.value;
  bool get isLoggedIn => AuthService.instance.isLoggedIn;
  String? get accountEmail => AuthService.instance.currentEmail;
  bool get firebaseReady => AuthService.instance.firebaseReady;

  void _onStatusChanged() => notifyListeners();

  void _onAuthChanged(User? user) {
    notifyListeners();
    if (user != null) {
      _startRealtime(user.uid);
      unawaited(SyncService.instance.syncNow());
    } else {
      _stopRealtime();
      unawaited(SyncService.instance.refreshPendingCount());
    }
  }

  void _startRealtime(String uid) {
    if (_listeningUid == uid && _bellSub != null) return;
    _stopRealtime();
    _listeningUid = uid;
    _lastBellMs = 0;

    // Ring -> pull. The first snapshot is just the current bell
    // state; the login sync already covers it, so only later
    // changes trigger a pull.
    var firstEvent = true;
    _bellSub = SyncService.bellRef(uid).snapshots().listen(
      (snapshot) {
        final updatedAt =
            (snapshot.data()?['updated_at'] as num?)?.toInt() ?? 0;
        if (firstEvent) {
          firstEvent = false;
          _lastBellMs = updatedAt;
          return;
        }
        if (updatedAt <= _lastBellMs) return;
        _lastBellMs = updatedAt;
        _scheduleSync();
      },
      onError: (_) {
        // Listener errors (offline, permission) are covered by the
        // resume + 15-minute safety syncs.
      },
    );

    // Local queue watcher: pushes this phone's entries soon after
    // they are saved. Local database only, no cloud reads.
    _queueTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      unawaited(_pushIfPending());
    });

    // Safety net only; realtime does the real work.
    _safetyTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      unawaited(SyncService.instance.syncNow());
    });
  }

  void _stopRealtime() {
    _bellSub?.cancel();
    _bellSub = null;
    _queueTimer?.cancel();
    _queueTimer = null;
    _safetyTimer?.cancel();
    _safetyTimer = null;
    _debounce?.cancel();
    _debounce = null;
    _listeningUid = null;
  }

  void _scheduleSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      unawaited(SyncService.instance.syncNow());
    });
  }

  Future<void> _pushIfPending() async {
    if (SyncService.instance.status.value.syncing) return;
    // After a failed push (usually no internet), wait before
    // retrying so an offline phone is not hammering sync.
    if (DateTime.now().difference(_lastPushAttempt) <
        const Duration(seconds: 20)) {
      return;
    }
    await SyncService.instance.refreshPendingCount();
    if (SyncService.instance.status.value.pendingCount > 0) {
      _lastPushAttempt = DateTime.now();
      await SyncService.instance.syncNow();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && isLoggedIn) {
      unawaited(SyncService.instance.syncNow());
    }
  }

  Future<void> syncNow() => SyncService.instance.syncNow();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopRealtime();
    _authSub?.cancel();
    SyncService.instance.status.removeListener(_onStatusChanged);
    super.dispose();
  }
}
