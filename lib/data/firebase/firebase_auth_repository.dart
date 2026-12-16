import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this.auth);

  final FirebaseAuth auth;

  static AppUser? _map(User? u) => u == null
      ? null
      : AppUser(uid: u.uid, email: u.email ?? '', name: u.displayName ?? '');

  static AppException _error(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return const AppException('err_email_invalid');
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'INVALID_LOGIN_CREDENTIALS':
          return const AppException('err_login_failed');
        case 'email-already-in-use':
          return const AppException('err_email_in_use');
        case 'weak-password':
          return const AppException('err_password_short');
        case 'network-request-failed':
          return const AppException('err_network');
        case 'too-many-requests':
          return const AppException('err_too_many');
        case 'user-disabled':
          return const AppException('err_user_disabled');
      }
      return AppException('err_generic', detail: e.code);
    }
    return AppException('err_generic', detail: '$e');
  }

  @override
  AppUser? get currentUser => _map(auth.currentUser);

  @override
  Future<AppUser?> restoreSession() async {
    // Wait for Firebase to restore the persisted session.
    final user = await auth.authStateChanges().first;
    return _map(user);
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _map(cred.user)!;
    } catch (e) {
      throw _error(e);
    }
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user?.updateDisplayName(name.trim());
      return AppUser(
        uid: cred.user!.uid,
        email: email.trim(),
        name: name.trim(),
      );
    } catch (e) {
      throw _error(e);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw _error(e);
    }
  }

  @override
  Future<void> signOut() => auth.signOut();
}
