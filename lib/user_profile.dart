import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.fullName,
    required this.email,
    required this.role,
    required this.photoUrl,
    required this.createdAt,
  });

  final String fullName;
  final String email;
  final String role;
  final String photoUrl;
  final Timestamp createdAt;

  static UserProfile fromData(Map<String, dynamic>? data) {
    if (data == null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'missing-profile',
      );
    }
    if (data['role'] != 'customer' && data['role'] != 'owner') {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'invalid-role');
    }
    if (data.length != 5 ||
        data['fullName'] is! String ||
        data['email'] is! String ||
        data['photoUrl'] is! String ||
        data['createdAt'] is! Timestamp) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'invalid-profile',
      );
    }
    return UserProfile(
      fullName: data['fullName'],
      email: data['email'],
      role: data['role'],
      photoUrl: data['photoUrl'],
      createdAt: data['createdAt'],
    );
  }
}
