import 'package:firebase_auth/firebase_auth.dart' as fb;
import '../../core/errors/exceptions.dart';
import '../../domain/models/user_account.dart';
import '../../domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final fb.FirebaseAuth _auth;

  UserAccount? _toAccount(fb.User? u) {
    if (u == null) return null;
    return UserAccount(
      uid: u.uid,
      email: u.email ?? '',
      displayName: u.displayName ?? (u.email?.split('@').first ?? 'Farmer'),
      emailVerified: u.emailVerified,
    );
  }

  @override
  UserAccount? get currentUser => _toAccount(_auth.currentUser);

  @override
  Stream<UserAccount?> authStateChanges() =>
      _auth.authStateChanges().map(_toAccount);

  @override
  Future<UserAccount> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (displayName.trim().isNotEmpty) {
        await cred.user?.updateDisplayName(displayName.trim());
      }
      await cred.user?.sendEmailVerification();
      await cred.user?.reload();
      final acc = _toAccount(_auth.currentUser ?? cred.user);
      if (acc == null) throw AuthException('Failed to create account.');
      return acc;
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Sign up failed (${e.code}).');
    }
  }

  @override
  Future<UserAccount> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final acc = _toAccount(cred.user);
      if (acc == null) throw AuthException('Sign in failed.');
      return acc;
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Sign in failed (${e.code}).');
    }
  }

  @override
  Future<UserAccount> enterDemoAccount() async {
    const demo = UserAccount(
      uid: 'demo_owner_uid',
      email: 'owner@dairyledger.demo',
      displayName: 'Rajesh Patil (Demo)',
      emailVerified: true,
      isDemo: true,
    );
    return demo;
  }

  @override
  Future<void> sendEmailVerification() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  @override
  Future<UserAccount?> reloadUser() async {
    await _auth.currentUser?.reload();
    return _toAccount(_auth.currentUser);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Could not send reset email.');
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
