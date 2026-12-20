import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_service.dart';
import 'package:printpick/landing.dart';
import 'package:printpick/owner_dashboard.dart';
import 'package:printpick/role_gate.dart';
import 'package:printpick/user_profile.dart';
import 'package:printpick/welcome.dart';

import 'customer_test.dart' show TestUser, pumpCustomer;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;
import 'role_integration_test.dart' show StubProfiles, profileData;
import 'account_deadline_test.dart' show WaitingProfiles;

class NativeTestValue {
  NativeTestValue(this.tag, this.fields);
  final int tag;
  final List<Object?> fields;
}

class NativeTestCodec extends StandardMessageCodec {
  @override
  void writeValue(WriteBuffer buffer, Object? value) {
    if (value is NativeTestValue) {
      buffer.putUint8(value.tag);
      super.writeValue(buffer, value.fields);
    } else {
      super.writeValue(buffer, value);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final codec = NativeTestCodec();
  final googleCalls = <String>[];
  int firebaseLogoutCalls = 0;
  bool failLogout = false;

  setUpAll(loadAndroidFonts);
  setUp(() async {
    //stub native services only in tests
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
      (_) async {
        final options = NativeTestValue(129, [
          'test-api-key',
          'test-app-id',
          'test-sender',
          'test-project',
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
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
        googleCalls.add(call.method);
        return null;
      },
    );
    for (final method in ['init', 'signOut']) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.google_sign_in_android.GoogleSignInApi.$method',
        (_) async {
          googleCalls.add(method);
          return const StandardMessageCodec().encodeMessage([null]);
        },
      );
    }
    for (final listener in [
      'registerIdTokenListener',
      'registerAuthStateListener',
    ]) {
      final eventChannel = 'test-auth-$listener';
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthHostApi.$listener',
        (_) async => const StandardMessageCodec().encodeMessage([eventChannel]),
      );
      messenger.setMockMethodCallHandler(
        MethodChannel(eventChannel),
        (_) async => null,
      );
    }
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthHostApi.signOut',
      (_) async {
        firebaseLogoutCalls++;
        return const StandardMessageCodec().encodeMessage(
          failLogout
              ? ['network-request-failed', 'Test network failure', null]
              : [null],
        );
      },
    );
  });

  Future<void> enterCustomer(WidgetTester tester) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpCustomer(tester, user: TestUser(displayName: 'Logout Fixture'));
    await tester.tap(find.text('Logout Fixture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
  }

  testWidgets('logout calls both services and removes the customer route', (
    tester,
  ) async {
    await enterCustomer(tester);
    expect(googleCalls, contains('signOut'));
    expect(firebaseLogoutCalls, 1);
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(CustomerLandingPage), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CustomerLandingPage), findsNothing);
    failLogout = true;
    await enterCustomer(tester);
    expect(firebaseLogoutCalls, 2);
    expect(find.byType(CustomerLandingPage), findsOneWidget);
    expect(
      find.text('Check your internet connection and try again.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    failLogout = false;
    await tester.tap(find.text('Logout Fixture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(firebaseLogoutCalls, 3);
    expect(find.byType(WelcomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: OwnerDashboardPage(user: TestUser(), fullName: 'Owner Fixture'),
      ),
    );
    await tester.pumpAndSettle();
    failLogout = true;
    await tester.tap(find.text('Owner Fixture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(find.byType(OwnerDashboardPage), findsOneWidget);
    expect(
      find.text('Check your internet connection and try again.'),
      findsOneWidget,
    );
    failLogout = false;
    await tester.tap(find.text('Owner Fixture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(firebaseLogoutCalls, 5);
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(find.byType(WelcomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    final profiles = StubProfiles('owner')
      ..failure = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    await tester.pumpWidget(
      MaterialApp(
        home: RoleGate(user: TestUser(), profileService: profiles),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(firebaseLogoutCalls, 6);
    expect(find.byType(WelcomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    final waitingProfiles = WaitingProfiles();
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: RoleGate(user: TestUser(), profileService: waitingProfiles),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final callsBefore = firebaseLogoutCalls;
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(firebaseLogoutCalls, callsBefore + 1);
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(waitingProfiles.activeChecks.single!(), isFalse);
    waitingProfiles.requests.single.complete(
      UserProfile.fromData(profileData('owner')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
