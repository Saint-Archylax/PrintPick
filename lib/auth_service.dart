import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_diagnostics.dart';

class AuthService {
  static bool firebaseReady = false;
  static final GoogleSignIn googleSignIn = GoogleSignIn();

  static Future<void> initializeFirebase({bool forGoogleSignIn = false}) async {
    if (firebaseReady) return;
    final started = beginFirebaseDiagnostic('firebase.initialize');
    try {
      //read the android firebase configuration
      await Firebase.initializeApp();
      firebaseReady = true;
      endFirebaseDiagnostic('firebase.initialize', started);
    } catch (error) {
      endFirebaseDiagnostic('firebase.initialize', started, error: error);
      if (forGoogleSignIn) {
        logGoogleAuth('firebase.initialize', 'error', error: error);
      }
      throw FirebaseException(plugin: 'firebase_core', code: 'setup-required');
    }
  }

  Future<User?> login(String email, String password) async {
    await initializeFirebase();
    final auth = FirebaseAuth.instance;
    //login with email
    final started = beginFirebaseDiagnostic('auth.password_sign_in');
    late UserCredential result;
    try {
      result = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      endFirebaseDiagnostic('auth.password_sign_in', started);
    } catch (error) {
      endFirebaseDiagnostic('auth.password_sign_in', started, error: error);
      rethrow;
    }
    if (result.user == null) return null;
    //check email verification before navigation
    if (!result.user!.emailVerified) {
      final verificationStarted = beginFirebaseDiagnostic(
        'auth.send_verification',
      );
      try {
        await result.user!.sendEmailVerification();
        endFirebaseDiagnostic('auth.send_verification', verificationStarted);
      } catch (error) {
        endFirebaseDiagnostic(
          'auth.send_verification',
          verificationStarted,
          error: error,
        );
        rethrow;
      } finally {
        await auth.signOut();
      }
      throw FirebaseAuthException(code: 'email-not-verified');
    }
    return result.user;
  }

  Future<User?> signInWithGoogle() async {
    logGoogleAuth('signInWithGoogle', 'start');
    await initializeFirebase(forGoogleSignIn: true);
    logGoogleAuth('firebase.initialize', 'ready');

    var stage = 'google.signIn';
    int? started;
    try {
      logGoogleAuth(stage, 'start');
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        logGoogleAuth(stage, 'cancelled');
        return null;
      }
      logGoogleAuth(stage, 'ok');

      stage = 'google.authentication';
      logGoogleAuth(stage, 'start');
      final googleAuth = await googleUser.authentication;
      if (kDebugMode) {
        final hasCredentials =
            googleAuth.accessToken?.isNotEmpty == true ||
            googleAuth.idToken?.isNotEmpty == true;
        logGoogleAuth(stage, hasCredentials ? 'obtained' : 'missing');
      }

      stage = 'GoogleAuthProvider.credential';
      logGoogleAuth(stage, 'start');
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      logGoogleAuth(stage, 'ok');

      stage = 'firebase.signInWithCredential';
      logGoogleAuth(stage, 'start');
      started = beginFirebaseDiagnostic('auth.google_credential');
      final result = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      endFirebaseDiagnostic('auth.google_credential', started);
      final user = result.user;
      logGoogleAuth(stage, user == null ? 'no_user' : 'ok');
      return user;
    } catch (error) {
      logGoogleAuth(stage, 'error', error: error);
      if (started != null) {
        endFirebaseDiagnostic('auth.google_credential', started, error: error);
      }
      rethrow;
    }
  }

  Future<void> signOut() async {
    await googleSignIn.signOut();
    await FirebaseAuth.instance.signOut();
  }

  Future<void> resetPassword(String email) async {
    await initializeFirebase();
    //send a password reset email
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }
}

String? validateEmail(String email) {
  if (email.isEmpty) return 'Please enter your email.';
  final parts = email.split('@');
  if (parts.length != 2 ||
      parts[0].isEmpty ||
      !parts[1].contains('.') ||
      parts[1].startsWith('.') ||
      parts[1].endsWith('.') ||
      email.contains('..') ||
      email.contains(' ') ||
      email.contains('\n') ||
      email.contains('\t')) {
    return 'Please enter a valid email address.';
  }
  return null;
}

String authenticationMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'The email or password is incorrect.';
      case 'email-not-verified':
        return 'A verification link was sent. Verify your email, then log in again.';
      case 'user-disabled':
        return 'This account is unavailable. Please contact the shop.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Check your internet connection and try again.';
      case 'operation-not-allowed':
      case 'configuration-not-found':
      case 'app-not-authorized':
      case 'invalid-api-key':
        return 'Sign-in setup is incomplete. Please complete the app setup.';
      case 'account-exists-with-different-credential':
        return 'Please sign in using your original sign-in method.';
      default:
        return 'Sign-in could not finish. Please try again.';
    }
  }
  if (error is FirebaseException) {
    return 'Sign-in setup is incomplete. Please complete the app setup.';
  }
  return 'Sign-in could not finish. Check your connection and app setup.';
}
