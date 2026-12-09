import '../models/user_account.dart';

abstract class AuthRepository {
  UserAccount? get currentUser;
  Stream<UserAccount?> authStateChanges();

  Future<UserAccount> signUp({
    required String email,
    required String password,
    required String displayName,
  });

  Future<UserAccount> signIn({
    required String email,
    required String password,
  });

  Future<UserAccount> enterDemoAccount();

  Future<void> sendEmailVerification();
  Future<UserAccount?> reloadUser();
  Future<void> sendPasswordResetEmail(String email);
  Future<void> signOut();
}
