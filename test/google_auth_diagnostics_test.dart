import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_service.dart';
import 'package:printpick/firebase_diagnostics.dart';

import 'logout_test.dart' show NativeTestCodec, NativeTestValue;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final codec = NativeTestCodec();
  const firebase =
      'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthHostApi';
  const prefix = '[PrintPick GoogleAuth]';
  const private = 'private@example.invalid';
  final logs = <String>[];
  late DebugPrintCallback originalPrint;
  String failure = '';
  int firebaseCalls = 0;

  setUp(() async {
    failure = '';
    firebaseCalls = 0;
    logs.clear();
    originalPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
      (_) async {
        final options = NativeTestValue(129, [
          'test-key',
          'test-app',
          'test-sender',
          'test-project',
          ...List.filled(10, null),
        ]);
        return codec.encodeMessage([
          [
            NativeTestValue(130, [
              '[DEFAULT]',
              options,
              false,
              <String, Object?>{},
            ]),
          ],
        ]);
      },
    );
    await AuthService.initializeFirebase();
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_sign_in'),
      (call) async {
        if (call.method == 'signIn') {
          if (failure == 'cancel') {
            throw PlatformException(code: 'sign_in_canceled');
          }
          if (failure == 'selection') {
            throw PlatformException(
              code: 'sign_in_failed',
              message:
                  'com.google.android.gms.common.api.ApiException: 10: $private',
              details: 'private-details',
            );
          }
          return {
            'email': private,
            'id': 'private-id',
            'idToken': 'private-id-token',
          };
        }
        if (call.method == 'getTokens') {
          if (failure == 'credentials') {
            throw PlatformException(code: 'network_error', message: private);
          }
          return {'accessToken': 'private-access-token'};
        }
        return null;
      },
    );
    await AuthService.googleSignIn.signOut();
    for (final listener in [
      'registerIdTokenListener',
      'registerAuthStateListener',
    ]) {
      final channel = 'test-auth-$listener';
      messenger.setMockMessageHandler(
        '$firebase.$listener',
        (_) async => codec.encodeMessage([channel]),
      );
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    messenger.setMockMessageHandler('$firebase.signInWithCredential', (
      _,
    ) async {
      firebaseCalls++;
      if (failure == 'firebase') {
        return codec.encodeMessage(['network-request-failed', private, null]);
      }
      final info = NativeTestValue(143, [
        'private-uid',
        private,
        null,
        null,
        null,
        false,
        true,
        null,
        null,
        null,
        null,
        null,
      ]);
      final user = NativeTestValue(142, [info, []]);
      return codec.encodeMessage([
        NativeTestValue(141, [failure == 'no-user' ? null : user, null, null]),
      ]);
    });
  });

  tearDown(() {
    debugPrint = originalPrint;
    expect(logs.join('\n'), isNot(contains('private')));
  });

  test('unknown codes, messages and platform details stay private', () {
    for (final error in [
      PlatformException(
        code: private,
        message: 'ApiException: 123456: $private',
        details: private,
      ),
      FirebaseAuthException(code: private, email: private, message: private),
    ]) {
      logGoogleAuth('google.signIn', 'error', error: error);
      expect(logs.last, endsWith('code=unrecognized'));
    }
  });

  test('cancellation returns null without calling firebase', () async {
    failure = 'cancel';
    expect(await AuthService().signInWithGoogle(), isNull);
    expect(
      logs,
      containsAllInOrder([
        '$prefix stage=signInWithGoogle event=start',
        '$prefix stage=google.signIn event=start',
        '$prefix stage=google.signIn event=cancelled',
      ]),
    );
    expect(firebaseCalls, 0);
    expect(logs.join('\n'), isNot(contains('event=error')));
  });

  test(
    'selection failure preserves native status and generic feedback',
    () async {
      failure = 'selection';
      await expectLater(
        AuthService().signInWithGoogle(),
        throwsA(
          isA<PlatformException>().having(
            authenticationMessage,
            'feedback',
            'Sign-in could not finish. Check your connection and app setup.',
          ),
        ),
      );
      expect(
        logs,
        contains(
          '$prefix stage=google.signIn event=error '
          'type=PlatformException code=sign_in_failed api_status=10',
        ),
      );
      expect(firebaseCalls, 0);
    },
  );

  test('credential retrieval failure stays at the google stage', () async {
    failure = 'credentials';
    await expectLater(
      AuthService().signInWithGoogle(),
      throwsA(isA<PlatformException>()),
    );
    expect(logs, contains('$prefix stage=google.signIn event=ok'));
    expect(
      logs.last,
      '$prefix stage=google.authentication event=error '
      'type=PlatformException code=network_error',
    );
    expect(firebaseCalls, 0);
  });

  test(
    'firebase failure keeps the original exception code and stage',
    () async {
      failure = 'firebase';
      await expectLater(
        AuthService().signInWithGoogle(),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'network-request-failed',
          ),
        ),
      );
      expect(
        logs,
        contains(
          '$prefix stage=firebase.signInWithCredential '
          'event=error type=FirebaseAuthException code=network-request-failed',
        ),
      );
      expect(firebaseCalls, 1);
    },
  );

  test(
    'a missing firebase user is distinct from a cancelled chooser',
    () async {
      failure = 'no-user';
      expect(await AuthService().signInWithGoogle(), isNull);
      expect(
        logs.last,
        '$prefix stage=firebase.signInWithCredential event=no_user',
      );
      expect(firebaseCalls, 1);
    },
  );

  test(
    'success requires the firebase result and does not print credentials',
    () async {
      final user = await AuthService().signInWithGoogle();
      expect(user?.uid, 'private-uid');
      expect(firebaseCalls, 1);
      expect(
        logs,
        containsAllInOrder([
          '$prefix stage=google.signIn event=ok',
          '$prefix stage=google.authentication event=obtained',
          '$prefix stage=GoogleAuthProvider.credential event=ok',
          '$prefix stage=firebase.signInWithCredential event=start',
          '$prefix stage=firebase.signInWithCredential event=ok',
        ]),
      );
    },
  );
}
