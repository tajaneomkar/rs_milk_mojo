import '../models/app_user.dart';

abstract class AuthRepository {
  AppUser? get currentUser;

  /// Completes once the stored session (if any) has been restored.
  Future<AppUser?> restoreSession();

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}
