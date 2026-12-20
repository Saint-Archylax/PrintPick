import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';

import 'package:printpick/firebase_diagnostics.dart';
import 'package:printpick/role_gate.dart';
import 'package:printpick/user_profile_service.dart';

import 'role_integration_test.dart'
    show ProfileUser, ProfileAuth, ProfileDatabase, profileData;

void main() {
  final logs = <String>[];
  late DebugPrintCallback originalPrint;
  setUp(() {
    logs.clear();
    originalPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
  });
  tearDown(() => debugPrint = originalPrint);

  test(
    'diagnostics omit private metadata and report safe timing and cause',
    () {
      final started = beginFirebaseDiagnostic('profile.server_get');
      endFirebaseDiagnostic(
        'profile.server_get',
        started,
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message:
              'Unable to resolve host private@example.invalid '
              'users/private-uid password=secret token=eyJ.private.secret',
        ),
      );
      final output = logs.join('\n');
      expect(output, contains('event=start'));
      expect(output, matches(RegExp(r'elapsed_ms=\d+')));
      expect(output, contains('code=unavailable detail=dns-resolution'));
      for (final value in [
        'private',
        'secret',
        'password',
        'token',
        'eyJ',
        '@',
      ]) {
        expect(output, isNot(contains(value)));
      }
      endFirebaseDiagnostic(
        'profile.server_get',
        started,
        error: FirebaseException(
          plugin: 'private-plugin',
          code: 'private-code',
          message: 'private-details',
        ),
      );
      expect(logs.last, contains('plugin=non-firebase code=unrecognized'));
      expect(logs.last, isNot(contains('private')));
    },
  );

  test(
    'profile diagnostics distinguish retrieval creation and validation',
    () async {
      final user = ProfileUser();
      final db = ProfileDatabase()..record = profileData('owner');
      final service = UserProfileService(database: db, auth: ProfileAuth(user));
      await service.loadProfile(user);
      expect(
        logs.any((line) => line.contains('profile.server_get event=ok')),
        isTrue,
      );
      expect(
        logs.any((line) => line.contains('profile.validate event=ok')),
        isTrue,
      );
      expect(
        logs.any((line) => line.contains('profile.create_if_missing')),
        isFalse,
      );
      logs.clear();
      db.record = null;
      await service.loadProfile(user);
      expect(
        logs.any((line) => line.contains('profile.create_if_missing event=ok')),
        isTrue,
      );
      expect(
        logs.any((line) => line.contains('profile.server_reread event=ok')),
        isTrue,
      );
      final failure = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      );
      db.failure = failure;
      logs.clear();
      await expectLater(service.loadProfile(user), throwsA(same(failure)));
      expect(logs.last, contains('profile.server_get event=error'));
      expect(logs.any((line) => line.contains('profile.validate')), isFalse);
      expect(
        logs.any((line) => line.contains('profile.create_if_missing')),
        isFalse,
      );
    },
  );

  test('overall deadline has a safe distinct diagnostic code', () {
    final started = beginFirebaseDiagnostic('role.total');
    endFirebaseDiagnostic(
      'role.total',
      started,
      error: TimeoutException('private details must not be logged'),
    );
    expect(logs.last, contains('plugin=application code=verification-timeout'));
    expect(logs.last, isNot(contains('private')));
  });
  test('database failures distinguish network, timeout, denial and setup', () {
    for (final code in [
      'unavailable',
      'deadline-exceeded',
      'permission-denied',
      'cancelled',
      'aborted',
      'resource-exhausted',
      'not-found',
      'unknown',
    ]) {
      final message = roleMessage(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: code,
          message: 'private-user@example.invalid users/private-uid',
        ),
      );
      expect(message, isNot(contains(code)));
      expect(message, isNot(contains('private-user')));
      expect(message, isNot(contains('private-uid')));
    }
    expect(
      roleMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'invalid-profile'),
      ),
      contains('contact the printing shop'),
    );
    expect(
      roleMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'invalid-role'),
      ),
      contains('contact the printing shop'),
    );
  });
  test('authentication failures preserve email and session recovery', () {
    expect(
      roleMessage(FirebaseAuthException(code: 'verification-required')),
      contains('then log out and log in again'),
    );
    for (final code in [
      'user-token-expired',
      'invalid-user-token',
      'unauthenticated',
      'user-not-found',
    ]) {
      expect(
        roleMessage(FirebaseAuthException(code: code)),
        contains('Please log in again.'),
      );
    }
    expect(
      roleMessage(FirebaseAuthException(code: 'network-request-failed')),
      contains('Unable to connect.'),
    );
  });
}
