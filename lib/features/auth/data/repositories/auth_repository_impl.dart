import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';

GoogleSignIn _createPlatformGoogleSignIn() {
  final webId = AppConstants.googleWebClientId.trim();
  if (kIsWeb) {
    return GoogleSignIn(clientId: webId);
  }
  return GoogleSignIn(serverClientId: webId);
}

bool _isGoogleSignInUnsupportedPlatform() {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
}

class AuthRepositoryImpl implements AuthRepository {
  final FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  AuthRepositoryImpl({
    required FirebaseAuth firebaseAuth,
    required FirebaseFirestore firestore,
    GoogleSignIn? googleSignIn,
  })  : _firebaseAuth = firebaseAuth,
        _firestore = firestore,
        _googleSignIn = googleSignIn ?? _createPlatformGoogleSignIn();

  CollectionReference get _usersCollection => _firestore.collection('users');

  @override
  Stream<AppUser?> get authStateChanges {
    return _firebaseAuth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      return await _getUserFromFirestore(firebaseUser.uid);
    });
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = await _getUserFromFirestore(credential.user!.uid);
      if (user == null) {
        throw const AuthFailure('User data not found');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code));
    }
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    UserCredential? credential;
    try {
      credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;
      final userModel = UserModel(
        id: uid,
        name: name,
        email: email,
        phone: null,
        createdAt: DateTime.now(),
      );

      try {
        await _usersCollection.doc(uid).set(userModel.toMap());
      } catch (_) {
        await credential.user?.delete();
        throw const AuthFailure(
          'Could not save your profile. Please try again.',
        );
      }

      return userModel;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code));
    }
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    if (_isGoogleSignInUnsupportedPlatform()) {
      throw const AuthFailure(
        'Google sign-in is not available on this platform. Run the app on an Android device or emulator.',
      );
    }

    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthFailure('Sign in cancelled');
      }

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if (idToken == null) {
        throw const AuthFailure(
          'Could not get a Google ID token. Confirm the Web client ID is set and SHA-1 is registered in Firebase.',
        );
      }

      final oauthCredential = GoogleAuthProvider.credential(
        accessToken: accessToken,
        idToken: idToken,
      );
      final userCredential =
          await _firebaseAuth.signInWithCredential(oauthCredential);
      final firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw const AuthFailure('Authentication failed');
      }

      var appUser = await _getUserFromFirestore(firebaseUser.uid);
      if (appUser == null) {
        final email = firebaseUser.email;
        if (email == null || email.isEmpty) {
          throw const AuthFailure(
            'This Google account has no email. Use another account.',
          );
        }
        final name = _resolveGoogleDisplayName(firebaseUser, googleUser);
        final userModel = UserModel(
          id: firebaseUser.uid,
          name: name,
          email: email,
          phone: null,
          createdAt: DateTime.now(),
        );
        try {
          await _usersCollection.doc(firebaseUser.uid).set(userModel.toMap());
        } catch (_) {
          await firebaseUser.delete();
          throw const AuthFailure(
            'Could not save your profile. Please try again.',
          );
        }
        appUser = userModel;
      }

      return appUser;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e.code));
    } on MissingPluginException {
      throw const AuthFailure(
        'Google sign-in is not available on this platform. Run the app on an Android device or emulator.',
      );
    } on PlatformException catch (e) {
      throw AuthFailure(_mapGoogleSignInError(e));
    }
  }

  String _resolveGoogleDisplayName(
    User firebaseUser,
    GoogleSignInAccount googleUser,
  ) {
    final fromFirebase = firebaseUser.displayName?.trim();
    if (fromFirebase != null && fromFirebase.isNotEmpty) {
      return fromFirebase;
    }
    final fromGoogle = googleUser.displayName?.trim();
    if (fromGoogle != null && fromGoogle.isNotEmpty) {
      return fromGoogle;
    }
    final email = firebaseUser.email ?? googleUser.email;
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return 'User';
  }

  @override
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _firebaseAuth.signOut();
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) return null;
    return await _getUserFromFirestore(firebaseUser.uid);
  }

  Future<AppUser?> _getUserFromFirestore(String uid) async {
    final doc = await _usersCollection.doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromDocument(doc);
  }

  String _mapFirebaseAuthError(String code) {
    return switch (code) {
      'user-not-found' => 'No user found with this email',
      'wrong-password' => 'Incorrect password',
      'email-already-in-use' => 'An account already exists with this email',
      'weak-password' => 'Password is too weak',
      'invalid-email' => 'Invalid email address',
      'user-disabled' => 'This account has been disabled',
      'too-many-requests' => 'Too many attempts. Please try again later',
      'account-exists-with-different-credential' =>
        'An account already exists with this email using another sign-in method',
      'invalid-credential' =>
        'Sign-in failed. Check Google is enabled in Firebase and SHA-1 is registered',
      _ => 'Authentication failed. Please try again',
    };
  }

  String _mapGoogleSignInError(PlatformException e) {
    final code = e.code.toLowerCase();
    if (code == 'sign_in_canceled' || code == 'sign_in_cancelled') {
      return 'Sign in cancelled';
    }
    if (code == 'network_error') {
      return 'Network error. Check your internet connection.';
    }

    final details = '${e.message ?? ''} ${e.details ?? ''}'.toLowerCase();
    if (details.contains('10:') ||
        details.contains('api_not_connected') ||
        details.contains('developer_error')) {
      return 'Google sign-in is misconfigured. Add this PC\'s SHA-1 in Firebase Android settings and re-download google-services.json.';
    }
    if (details.contains('12500')) {
      return 'Google sign-in failed. Try another Google account, or check that Google sign-in is enabled in Firebase.';
    }
    return e.message ?? 'Google sign-in failed';
  }
}
