import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'user_profile.dart';
import 'firebase_diagnostics.dart';

class UserProfileService {
  UserProfileService({this.database, this.auth});
  final FirebaseFirestore? database;
  final FirebaseAuth? auth;

  Future<UserProfile> loadProfile(
    User user, {
    bool Function()? isActive,
  }) async {
    var operation = 'profile.access_check';
    var started = beginFirebaseDiagnostic(operation);
    try {
      if (user.uid.isEmpty || user.isAnonymous || !user.emailVerified) {
        throw FirebaseAuthException(code: 'verification-required');
      }
      final currentAuth = auth ?? FirebaseAuth.instance;
      void checkSession() {
        if (isActive != null && !isActive()) {
          throw FirebaseException(plugin: 'cloud_firestore', code: 'cancelled');
        }
        if (currentAuth.currentUser?.uid != user.uid) {
          throw FirebaseAuthException(code: 'user-token-expired');
        }
      }

      checkSession();
      endFirebaseDiagnostic(operation, started);
      final firestore = database ?? FirebaseFirestore.instance;
      final reference = firestore.collection('users').doc(user.uid);
      //get user profile from the server
      operation = 'profile.server_get';
      started = beginFirebaseDiagnostic(operation);
      var snapshot = await reference.get(
        const GetOptions(source: Source.server),
      );
      endFirebaseDiagnostic(operation, started);
      checkSession();
      if (!snapshot.exists) {
        //create only a missing customer profile
        operation = 'profile.create_if_missing';
        started = beginFirebaseDiagnostic(operation);
        await firestore.runTransaction((transaction) async {
          checkSession();
          final existing = await transaction.get(reference);
          checkSession();
          if (!existing.exists) {
            final name = user.displayName?.trim() ?? '';
            transaction.set(reference, {
              'fullName': name.isEmpty ? 'Customer' : name,
              'email': user.email ?? '',
              'role': 'customer',
              'photoUrl': user.photoURL ?? '',
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        });
        endFirebaseDiagnostic(operation, started);
        checkSession();
        operation = 'profile.server_reread';
        started = beginFirebaseDiagnostic(operation);
        snapshot = await reference.get(const GetOptions(source: Source.server));
        endFirebaseDiagnostic(operation, started);
      }
      operation = 'profile.validate';
      started = beginFirebaseDiagnostic(operation);
      checkSession();
      final profile = UserProfile.fromData(snapshot.data());
      endFirebaseDiagnostic(operation, started);
      return profile;
    } catch (error) {
      endFirebaseDiagnostic(operation, started, error: error);
      rethrow;
    }
  }
}
