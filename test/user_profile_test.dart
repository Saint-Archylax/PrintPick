import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/owner_dashboard.dart';
import 'package:printpick/user_profile.dart';

import 'customer_test.dart' show TestUser;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

void main() {
  setUpAll(loadAndroidFonts);

  Map<String, dynamic> data(String role) => {
    'fullName': 'Profile Fixture',
    'email': 'profile@example.invalid',
    'role': role,
    'photoUrl': '',
    'createdAt': Timestamp.fromMillisecondsSinceEpoch(1000),
  };

  test('only explicit supported roles and typed profiles are accepted', () {
    for (final role in ['customer', 'owner']) {
      final profile = UserProfile.fromData(data(role));
      expect(profile.role, role);
      expect(profile.fullName, 'Profile Fixture');
      expect(profile.createdAt.toDate().millisecondsSinceEpoch, 1000);
    }
    for (final role in ['', 'admin', 'Owner', 'staff']) {
      expect(
        () => UserProfile.fromData(data(role)),
        throwsA(isA<FirebaseException>()),
      );
    }
    expect(() => UserProfile.fromData(null), throwsA(isA<FirebaseException>()));
    for (final field in [
      'fullName',
      'email',
      'role',
      'photoUrl',
      'createdAt',
    ]) {
      final incomplete = data('owner')..remove(field);
      expect(
        () => UserProfile.fromData(incomplete),
        throwsA(isA<FirebaseException>()),
      );
    }
    expect(
      () => UserProfile.fromData({...data('owner'), 'createdAt': 'yesterday'}),
      throwsA(isA<FirebaseException>()),
    );
  });

  testWidgets(
    'owner dashboard has branding identity and logout with accessible sizing',
    (tester) async {
      phoneSize(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: OwnerDashboardPage(
            user: TestUser(displayName: 'Auth Name'),
            fullName: 'A long owner profile name for responsive layout testing',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Owner Dashboard'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.text('Owner'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Logout'));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomRight(find.text('Logout')).dy,
        lessThanOrEqualTo(568),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
