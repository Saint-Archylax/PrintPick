import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'firebase_diagnostics.dart';
import 'landing.dart';
import 'owner_dashboard.dart';
import 'user_profile.dart';
import 'user_profile_service.dart';
import 'welcome.dart';

class RoleGate extends StatefulWidget {
  const RoleGate({super.key, required this.user, this.profileService});
  final User user;
  final UserProfileService? profileService;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  UserProfile? profile;
  User? checkedUser;
  String? message;
  bool busy = false;
  bool pending = false;
  bool loggingOut = false;
  int attempt = 0;

  @override
  void initState() {
    super.initState();
    checkRole();
  }

  Future<void> checkRole() async {
    if (busy || pending || loggingOut) return;
    final user = widget.user;
    final request = ++attempt;
    final started = beginFirebaseDiagnostic('role.total');
    setState(() {
      busy = true;
      pending = true;
      profile = null;
      message = null;
    });
    try {
      final result = await readProfile(
        request,
        user,
      ).timeout(const Duration(seconds: 15));
      if (!mounted || request != attempt || loggingOut) return;
      if (widget.user.uid != user.uid) {
        throw FirebaseAuthException(code: 'user-token-expired');
      }
      if (result.role != 'customer' && result.role != 'owner') {
        throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'invalid-role',
        );
      }
      endFirebaseDiagnostic('role.total', started);
      setState(() {
        checkedUser = user;
        profile = result;
        busy = false;
      });
    } catch (error) {
      endFirebaseDiagnostic('role.total', started, error: error);
      if (!mounted || request != attempt || loggingOut) return;
      attempt++;
      setState(() {
        busy = false;
        message = roleMessage(error);
      });
    }
  }

  Future<UserProfile> readProfile(int request, User user) async {
    try {
      return await (widget.profileService ?? UserProfileService()).loadProfile(
        user,
        isActive: () =>
            mounted &&
            request == attempt &&
            widget.user.uid == user.uid &&
            !loggingOut,
      );
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  @override
  void dispose() {
    attempt++;
    super.dispose();
  }

  Future<void> signOut() async {
    if (loggingOut) return;
    attempt++;
    setState(() {
      loggingOut = true;
      busy = false;
      profile = null;
      message = 'Logging out...';
    });
    try {
      //sign out
      await AuthService().signOut();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const WelcomePage()),
      );
    } catch (error) {
      if (mounted) setState(() => message = roleMessage(error));
    } finally {
      if (mounted) setState(() => loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (profile?.role == 'customer' && checkedUser?.uid == widget.user.uid) {
      return CustomerLandingPage(user: checkedUser!);
    }
    if (profile?.role == 'owner' && checkedUser?.uid == widget.user.uid) {
      return OwnerDashboardPage(
        user: checkedUser!,
        fullName: profile!.fullName,
      );
    }
    return Scaffold(
      appBar: AppBar(toolbarHeight: 0, backgroundColor: backgroundColor),
      body: SingleChildScrollView(
        child: Center(
          child: SizedBox(
            width: 400,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 48),
                  const Text(
                    'Checking your account',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  if (busy)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    Text(
                      message ?? 'Your account could not be verified.',
                      style: const TextStyle(fontSize: 16, color: mutedColor),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: pending || loggingOut ? null : checkRole,
                      child: const Text('Retry'),
                    ),
                    if (pending && !loggingOut) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'The previous check is still ending. You can log out now.',
                        style: TextStyle(fontSize: 16, color: mutedColor),
                      ),
                    ],
                  ],
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: loggingOut ? null : signOut,
                    child: const Text('Logout'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String roleMessage(Object error) {
  if (error is TimeoutException) {
    return 'Account verification is taking too long. Please try again.';
  }
  if (error is FirebaseAuthException) {
    if (error.code == 'verification-required') {
      return 'Please verify your email, then log out and log in again.';
    }
    if (error.code == 'user-token-expired' ||
        error.code == 'invalid-user-token' ||
        error.code == 'unauthenticated' ||
        error.code == 'user-not-found') {
      return 'Please log in again.';
    }
    if (error.code == 'network-request-failed') {
      return 'Unable to connect. Please check your internet connection and try again.';
    }
    return authenticationMessage(error);
  }
  if (error is FirebaseException && error.plugin == 'cloud_firestore') {
    switch (error.code) {
      case 'permission-denied':
      case 'invalid-role':
      case 'missing-profile':
      case 'invalid-profile':
      case 'failed-precondition':
      case 'not-found':
        return 'Unable to access your account. Please contact the printing shop.';
      case 'unauthenticated':
        return 'Please log in again.';
      case 'unavailable':
        return 'Unable to connect. Please check your internet connection and try again.';
      case 'deadline-exceeded':
        return 'Account verification is taking too long. Please try again.';
      case 'cancelled':
      case 'aborted':
      case 'resource-exhausted':
        return 'Unable to check your account. Please try again.';
      default:
        return 'Unable to access your account. Please contact the printing shop.';
    }
  }
  return 'Unable to check your account. Please try again.';
}
