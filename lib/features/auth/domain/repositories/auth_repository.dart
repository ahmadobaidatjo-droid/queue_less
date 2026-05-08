import '../entities/app_user.dart';

abstract class AuthRepository {
  Stream<AppUser?> get authStateChanges;
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  });
  /// Uses Google Sign-In (Android/iOS when configured). Creates Firestore profile if new.
  Future<AppUser> signInWithGoogle();
  Future<void> signOut();
  Future<AppUser?> getCurrentUser();
}
