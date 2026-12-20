import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;

void logGoogleAuth(String stage, String event, {Object? error}) {
  if (!kDebugMode) return;
  final label = '[PrintPick GoogleAuth] stage=$stage event=$event';
  if (error == null) {
    debugPrint(label);
    return;
  }

  var code = 'none';
  var status = '';
  if (error is FirebaseException) {
    code = _safeFirebaseCode(error.code);
  } else if (error is PlatformException) {
    code =
        const [
          'sign_in_canceled',
          'sign_in_required',
          'network_error',
          'sign_in_failed',
          'failed_to_recover_auth',
          'user_recoverable_auth',
          'exception',
          'status',
          'channel-error',
          'null-error',
        ].contains(error.code)
        ? error.code
        : 'unrecognized';

    //keep only known google status numbers
    final parts = (error.message ?? '').split(':');
    if (parts.length >= 2 &&
        (parts.first == 'com.google.android.gms.common.api.ApiException' ||
            parts.first == 'ApiException')) {
      final number = parts[1].trim();
      if (const [
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '10',
        '13',
        '14',
        '15',
        '16',
        '17',
        '19',
        '20',
        '21',
        '22',
        '12500',
        '12501',
        '12502',
      ].contains(number)) {
        status = ' api_status=$number';
      }
    }
  }
  debugPrint('$label type=${error.runtimeType} code=$code$status');
}

int beginFirebaseDiagnostic(String operation) {
  if (!kDebugMode) return 0;
  debugPrint('[PrintPick auth] operation=$operation event=start');
  return DateTime.now().millisecondsSinceEpoch;
}

void endFirebaseDiagnostic(String operation, int started, {Object? error}) {
  if (!kDebugMode) return;
  final elapsed = DateTime.now().millisecondsSinceEpoch - started;
  if (error == null) {
    debugPrint(
      '[PrintPick auth] operation=$operation event=ok elapsed_ms=$elapsed',
    );
    return;
  }
  //log only known error details
  var plugin = 'non-firebase';
  var code = 'unrecognized';
  var detail = 'details-omitted';
  if (error is TimeoutException) {
    plugin = 'application';
    code = 'verification-timeout';
    detail = 'overall-deadline';
  }
  if (error is FirebaseException) {
    if (const [
      'firebase_auth',
      'cloud_firestore',
      'firebase_core',
    ].contains(error.plugin)) {
      plugin = error.plugin;
    }
    code = _safeFirebaseCode(error.code);
    final message = (error.message ?? '').toLowerCase();
    if (message.contains('unable to resolve host') ||
        message.contains('unknownhost') ||
        message.contains('name resolution')) {
      detail = 'dns-resolution';
    } else if (message.contains('sslhandshake') ||
        message.contains('certificate') ||
        message.contains('tls')) {
      detail = 'tls-or-certificate';
    } else if (message.contains('connection refused')) {
      detail = 'connection-refused';
    } else if (message.contains('client is offline')) {
      detail = 'client-offline';
    } else if (message.contains('timed out') || message.contains('timeout')) {
      detail = 'timeout';
    } else if (message.contains('insufficient permissions') ||
        message.contains('permission denied')) {
      detail = 'access-denied';
    } else if (message.contains('network error') ||
        message.contains('network is unreachable')) {
      detail = 'network-unreachable';
    }
  }
  debugPrint(
    '[PrintPick auth] operation=$operation event=error elapsed_ms=$elapsed '
    'plugin=$plugin code=$code detail=$detail',
  );
}

String _safeFirebaseCode(String code) {
  if (const [
    'unavailable',
    'deadline-exceeded',
    'permission-denied',
    'unauthenticated',
    'cancelled',
    'aborted',
    'resource-exhausted',
    'not-found',
    'unknown',
    'internal',
    'failed-precondition',
    'invalid-argument',
    'unimplemented',
    'data-loss',
    'network-request-failed',
    'user-token-expired',
    'invalid-user-token',
    'user-not-found',
    'user-disabled',
    'verification-required',
    'email-not-verified',
    'invalid-profile',
    'missing-profile',
    'invalid-role',
    'too-many-requests',
    'setup-required',
    'invalid-email',
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'operation-not-allowed',
    'configuration-not-found',
    'app-not-authorized',
    'invalid-api-key',
    'account-exists-with-different-credential',
    'credential-already-in-use',
    'invalid-oauth-provider',
    'invalid-oauth-client-id',
    'invalid-idp-response',
    'internal-error',
    'invalid-app-credential',
    'no-app',
    'duplicate-app',
    'not-initialized',
    'channel-error',
    'null-error',
  ].contains(code)) {
    return code;
  }
  return 'unrecognized';
}
