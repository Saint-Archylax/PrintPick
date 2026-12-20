import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/landing.dart';
import 'package:printpick/owner_dashboard.dart';
import 'package:printpick/role_gate.dart';
import 'package:printpick/user_profile.dart';
import 'package:printpick/user_profile_service.dart';

import 'role_integration_test.dart'
    show ProfileUser, ProfileAuth, ProfileDatabase, StubProfiles, profileData;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

class WaitingProfiles extends UserProfileService {
  final requests = <Completer<UserProfile>>[];
  final activeChecks = <bool Function()?>[];
  @override
  Future<UserProfile> loadProfile(User user, {bool Function()? isActive}) {
    final request = Completer<UserProfile>();
    requests.add(request);
    activeChecks.add(isActive);
    return request.future;
  }
}

class AnotherUser extends ProfileUser {
  @override
  String get uid => 'other-fixture-uid';
}

void main() {
  setUpAll(loadAndroidFonts);

  Future<void> openGate(
    WidgetTester tester,
    UserProfileService service, {
    ProfileUser? user,
  }) async {
    phoneSize(tester, const Size(320, 568));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPrintPickTheme(),
        home: RoleGate(user: user ?? ProfileUser(), profileService: service),
      ),
    );
    await tester.pump();
  }

  testWidgets('one deadline stops loading and blocks overlap and late access', (
    tester,
  ) async {
    final profiles = WaitingProfiles();
    final user = ProfileUser();
    await openGate(tester, profiles, user: user);
    expect(user.reloads, 0);
    expect(find.text('Logout'), findsOneWidget);
    await tester.pump(const Duration(seconds: 14));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('taking too long'), findsOneWidget);
    expect(profiles.activeChecks.single!(), isFalse);
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Retry'))
          .onPressed,
      isNull,
    );
    expect(profiles.requests.length, 1);
    profiles.requests.first.complete(
      UserProfile.fromData(profileData('owner')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(find.byType(CustomerLandingPage), findsNothing);
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Retry'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(profiles.requests.length, 2);
    profiles.requests.last.complete(
      UserProfile.fromData(profileData('customer')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CustomerLandingPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'late network error is consumed after timeout and Retry is released',
    (tester) async {
      final profiles = WaitingProfiles();
      await openGate(tester, profiles);
      await tester.pump(const Duration(seconds: 15));
      profiles.requests.single.completeError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('taking too long'), findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Retry'),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final duringTransaction in [false, true]) {
    testWidgets(
      'deadline prevents late creation during transaction=$duringTransaction',
      (tester) async {
        final pause = Completer<void>();
        final db = ProfileDatabase();
        if (duringTransaction) {
          db.transactionReadDelay = pause.future;
        } else {
          db.readDelay = pause.future;
        }
        final user = ProfileUser();
        final service = UserProfileService(
          database: db,
          auth: ProfileAuth(user),
        );
        await openGate(tester, service, user: user);
        await tester.pump(const Duration(seconds: 15));
        expect(find.textContaining('taking too long'), findsOneWidget);
        pause.complete();
        await tester.pumpAndSettle();
        expect(db.writes, isEmpty);
        expect(db.transactions, duringTransaction ? 1 : 0);
        expect(find.byType(CustomerLandingPage), findsNothing);
        expect(find.byType(OwnerDashboardPage), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('disposal invalidates a pending result', (tester) async {
    final profiles = WaitingProfiles();
    await openGate(tester, profiles);
    await tester.pumpWidget(const MaterialApp(home: Text('Another page')));
    expect(profiles.activeChecks.single!(), isFalse);
    profiles.requests.single.complete(
      UserProfile.fromData(profileData('owner')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Another page'), findsOneWidget);
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a changed user cannot inherit a previously verified interface', (
    tester,
  ) async {
    final profiles = StubProfiles('owner');
    await openGate(tester, profiles);
    await tester.pumpAndSettle();
    expect(find.byType(OwnerDashboardPage), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPrintPickTheme(),
        home: RoleGate(user: AnotherUser(), profileService: profiles),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(find.byType(CustomerLandingPage), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'timeout and Logout remain reachable with large text and keyboard',
    (tester) async {
      final profiles = WaitingProfiles();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetViewInsets);
      await openGate(tester, profiles);
      await tester.pump(const Duration(seconds: 15));
      await tester.ensureVisible(find.text('Logout'));
      await tester.pump();
      expect(
        tester.getBottomRight(find.text('Logout')).dy,
        lessThanOrEqualTo(348),
      );
      profiles.requests.single.complete(
        UserProfile.fromData(profileData('owner')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
