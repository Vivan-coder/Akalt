import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  bool get hasPassword =>
      currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  Future<void> signIn(String email, String password) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    // Repairs accounts whose profile write failed during sign-up.
    await _ensureProfile(result.user!);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
    required String role,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await result.user!.updateDisplayName(username);
    await _ensureProfile(result.user!, username: username, role: role);
  }

  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    await _ensureProfile(result.user!);
  }

  Future<void> _ensureProfile(
    User user, {
    String? username,
    String role = 'user',
  }) async {
    final ref = _firestore.collection('users').doc(user.uid);
    final existing = (await ref.get()).data();
    if (existing != null) {
      // The first version kept these where every user could read them.
      if (existing.containsKey('email') || existing.containsKey('fcmToken')) {
        await ref.update({
          'email': FieldValue.delete(),
          'fcmToken': FieldValue.delete(),
        });
      }
      return;
    }

    final fallbackName = user.displayName ?? user.email?.split('@').first;
    await ref.set(
      UserModel(
        uid: user.uid,
        username: username ?? fallbackName ?? 'Akalt user',
        photoUrl: user.photoURL,
        role: role,
      ).toMap(),
    );
    await ref.collection('private').doc('account').set({
      'email': user.email,
      'fcmTokens': <String>[],
    });
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> changePassword(String current, String updated) async {
    await _reauthenticate(current);
    await currentUser!.updatePassword(updated);
  }

  /// Firebase only allows sensitive changes shortly after signing in.
  Future<void> _reauthenticate(String? password) async {
    final user = currentUser!;
    if (hasPassword) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: user.email!,
          password: password ?? '',
        ),
      );
    } else if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
    } else {
      await user.reauthenticateWithProvider(GoogleAuthProvider());
    }
  }

  /// Deletes the account. [deleteContent] runs after the identity check and
  /// before the login disappears, while the user can still delete their data.
  Future<void> deleteAccount({
    String? password,
    required Future<void> Function(String uid) deleteContent,
  }) async {
    await _reauthenticate(password);
    final user = currentUser!;
    await deleteContent(user.uid);
    final ref = _firestore.collection('users').doc(user.uid);
    await ref.collection('private').doc('account').delete();
    await ref.delete();
    await user.delete();
  }

  Future<void> signOut() => _auth.signOut();

  Stream<UserModel?> streamUserDetails(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : UserModel.fromMap(data);
    });
  }
}

/// Turns Firebase error codes into something a person can act on.
String authErrorMessage(Object error) {
  if (error is! FirebaseAuthException) {
    return 'Something went wrong. Please try again.';
  }
  switch (error.code) {
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Incorrect email or password.';
    case 'invalid-email':
      return 'That email address is not valid.';
    case 'email-already-in-use':
      return 'An account with this email already exists. Try logging in.';
    case 'weak-password':
      return 'Choose a stronger password.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'too-many-requests':
      return 'Too many attempts. Wait a few minutes and try again.';
    case 'network-request-failed':
      return 'No internet connection.';
    case 'operation-not-allowed':
      return 'This sign-in method is not enabled yet.';
    case 'canceled':
    case 'web-context-canceled':
    case 'web-context-cancelled':
    case 'popup-closed-by-user':
      return 'Sign-in was cancelled.';
    default:
      return error.message ?? 'Something went wrong. Please try again.';
  }
}
