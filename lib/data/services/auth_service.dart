import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Firebase Authentication wrapper (email/password + Google).
///
/// The app must keep working fully offline: if Firebase failed to
/// initialise, [firebaseReady] is false, every call here degrades to a
/// friendly error / no-op, and the UI lets the shopkeeper straight into the
/// local app instead of locking them out of their own data.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool _firebaseReady = false;
  bool get firebaseReady => _firebaseReady;

  bool _googleInitialized = false;

  /// Call once from main() before runApp. Never throws.
  Future<void> initializeFirebase() async {
    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      _firebaseReady = false;
    }
  }

  FirebaseAuth? get _auth => _firebaseReady ? FirebaseAuth.instance : null;

  User? get currentUser => _auth?.currentUser;

  bool get isLoggedIn => currentUser != null;

  String? get currentEmail => currentUser?.email;

  Stream<User?> get authStateChanges =>
      _auth?.authStateChanges() ?? Stream<User?>.value(null);

  Future<UserCredential> signInWithEmail(String email, String password) {
    final auth = _requireAuth();
    return auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> registerWithEmail(String email, String password) {
    final auth = _requireAuth();
    return auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) {
    final auth = _requireAuth();
    return auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Google sign-in. Returns null when the user cancels the account picker.
  Future<UserCredential?> signInWithGoogle() async {
    final auth = _requireAuth();
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'google-no-id-token',
        message:
            'Google sign-in did not return a token. '
            'Please try email login, or check the Firebase setup.',
      );
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return auth.signInWithCredential(credential);
  }

  /// How the current account signs in: 'password', 'google.com', or null.
  String? get primaryProviderId {
    final user = currentUser;
    if (user == null || user.providerData.isEmpty) return null;
    return user.providerData.first.providerId;
  }

  bool get hasPasswordProvider =>
      currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  bool get hasGoogleProvider =>
      currentUser?.providerData.any((p) => p.providerId == 'google.com') ??
      false;

  /// Re-confirm an email/password account (Forgot PIN). Throws
  /// FirebaseAuthException on wrong password / no network.
  Future<void> reauthenticateWithPassword(String password) async {
    final user = currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No account is logged in on this phone.',
      );
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
  }

  /// Re-confirm a Google account (Forgot PIN). Returns false if the
  /// user cancels or picks a different Google account than the one
  /// logged in — a different account must never reset this shop's PIN.
  Future<bool> reauthenticateWithGoogle() async {
    final beforeUid = currentUser?.uid;
    if (beforeUid == null) return false;
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return false;
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) return false;
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    await currentUser!.reauthenticateWithCredential(credential);
    return currentUser?.uid == beforeUid;
  }

  /// Signs out of Firebase (and Google). Local shop data stays on the phone.
  Future<void> signOut() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {
      // Google sign-out is best-effort; Firebase sign-out below is what
      // actually ends the session.
    }
    await _auth?.signOut();
  }

  FirebaseAuth _requireAuth() {
    final auth = _auth;
    if (auth == null) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message:
            'Cloud login is unavailable on this device right now. '
            'Your shop data is safe and the app works offline.',
      );
    }
    return auth;
  }

  /// Human-readable message for auth errors, shown on the login screen.
  static String friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'This email address does not look correct.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email or password is wrong. Please check and try again.';
        case 'email-already-in-use':
          return 'An account with this email already exists. Please log in.';
        case 'weak-password':
          return 'Password is too weak. Use at least 6 characters.';
        case 'network-request-failed':
          return 'No internet connection. Connect and try again — '
              'your shop data stays safe on this phone.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a little and try again.';
        case 'operation-not-allowed':
          return 'This login method is not enabled yet. '
              'Please contact support.';
        default:
          return error.message ?? 'Login failed. Please try again.';
      }
    }
    if (error is GoogleSignInException) {
      return 'Google sign-in failed. Please try again or use email login.';
    }
    return 'Something went wrong. Please try again.';
  }
}
