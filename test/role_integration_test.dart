import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/landing.dart';
import 'package:printpick/owner_dashboard.dart';
import 'package:printpick/role_gate.dart';
import 'package:printpick/user_profile.dart';
import 'package:printpick/user_profile_service.dart';

import 'customer_test.dart' show TestUser;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

class ProfileUser extends TestUser {
  ProfileUser({this.verified = true, this.anonymous = false})
    : super(displayName: 'Auth Name', email: 'fixture@example.invalid');
  final bool verified;
  final bool anonymous;
  int reloads = 0;
  VoidCallback? onReload;
  @override
  Future<void> reload() async {
    reloads++;
    onReload?.call();
  }

  @override
  bool get emailVerified => verified;
  @override
  bool get isAnonymous => anonymous;
}

class ProfileAuth extends Fake implements FirebaseAuth {
  ProfileAuth(this.currentUser);
  @override
  User? currentUser;
}

Map<String, dynamic> profileData(String role) => {
  'fullName': 'Saved Profile Name',
  'email': 'saved@example.invalid',
  'role': role,
  'photoUrl': '',
  'createdAt': Timestamp(1234, 0),
};

//ignore: subtype_of_sealed_class
class ProfileSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  ProfileSnapshot(this.value);
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value;
}

//ignore: subtype_of_sealed_class
class ProfileReference extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  ProfileReference(this.db);
  final ProfileDatabase db;
  @override
  String get path => 'users/fixture-uid';
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    db.sources.add(options!.source);
    if (db.readDelay != null) await db.readDelay;
    if (db.failure != null) throw db.failure!;
    db.onRead?.call();
    return ProfileSnapshot(db.record);
  }
}

//ignore: subtype_of_sealed_class
class ProfileCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  ProfileCollection(this.db);
  final ProfileDatabase db;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    db.ids.add(path!);
    return ProfileReference(db);
  }
}

class ProfileTransaction extends Fake implements Transaction {
  ProfileTransaction(this.db);
  final ProfileDatabase db;
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> reference,
  ) async {
    if (db.transactionReadDelay != null) await db.transactionReadDelay;
    return ProfileSnapshot(db.record) as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> reference,
    T data, [
    SetOptions? options,
  ]) {
    final value = Map<String, dynamic>.from(data as Map);
    db.writes.add(value);
    db.record = {...value, 'createdAt': Timestamp(5678, 0)};
    return this;
  }
}

class ProfileDatabase extends Fake implements FirebaseFirestore {
  Map<String, dynamic>? record;
  Object? failure;
  VoidCallback? onRead;
  VoidCallback? beforeTransaction;
  Future<void>? readDelay;
  Future<void>? transactionReadDelay;
  int transactions = 0;
  final sources = <Source>[];
  final ids = <String>[];
  final writes = <Map<String, dynamic>>[];
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    expect(path, 'users');
    return ProfileCollection(this);
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    transactions++;
    beforeTransaction?.call();
    return transactionHandler(ProfileTransaction(this));
  }
}

class StubProfiles extends UserProfileService {
  StubProfiles(this.role);
  String role;
  Object? failure;
  int calls = 0;
  @override
  Future<UserProfile> loadProfile(
    User user, {
    bool Function()? isActive,
  }) async {
    calls++;
    if (failure != null) throw failure!;
    return UserProfile(
      fullName: 'Saved Profile Name',
      email: 'saved@example.invalid',
      role: role,
      photoUrl: '',
      createdAt: Timestamp(1, 0),
    );
  }
}

void main() {
  setUpAll(loadAndroidFonts);
  for (final error in [
    FirebaseAuthException(code: 'verification-required'),
    FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
  ]) {
    testWidgets(
      '${error.code} keeps retry and logout reachable with large text',
      (tester) async {
        phoneSize(tester, const Size(320, 568));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        addTearDown(tester.view.resetViewInsets);
        final profiles = StubProfiles('owner')..failure = error;
        await tester.pumpWidget(
          MaterialApp(
            home: RoleGate(user: ProfileUser(), profileService: profiles),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CustomerLandingPage), findsNothing);
        expect(find.byType(OwnerDashboardPage), findsNothing);
        expect(find.text('Retry'), findsOneWidget);
        if (error.code == 'verification-required') {
          expect(
            find.textContaining('then log out and log in again'),
            findsOneWidget,
          );
        }
        await tester.ensureVisible(find.text('Logout'));
        await tester.pumpAndSettle();
        expect(
          tester.getBottomRight(find.text('Logout')).dy,
          lessThanOrEqualTo(348),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  test('unexpected profile fields are rejected without repair', () {
    expect(
      () => UserProfile.fromData({...profileData('owner'), 'extra': true}),
      throwsA(isA<FirebaseException>()),
    );
  });
  late ProfileUser user;
  late ProfileAuth auth;
  late ProfileDatabase db;
  late UserProfileService service;
  setUp(() {
    user = ProfileUser();
    auth = ProfileAuth(user);
    db = ProfileDatabase();
    service = UserProfileService(database: db, auth: auth);
  });

  test(
    'confirmed missing UID profile is created once with a server timestamp',
    () async {
      final first = await service.loadProfile(user);
      expect(first.role, 'customer');
      expect(db.ids, ['fixture-uid']);
      expect(db.sources, [Source.server, Source.server]);
      expect(db.transactions, 1);
      expect(db.writes.single['role'], 'customer');
      expect(db.writes.single['createdAt'], isA<FieldValue>());
      expect(db.writes.single.keys.toSet(), {
        'fullName',
        'email',
        'role',
        'photoUrl',
        'createdAt',
      });
      final again = await service.loadProfile(user);
      expect(again.createdAt, first.createdAt);
      expect(db.writes.length, 1);
    },
  );

  for (final role in ['customer', 'owner']) {
    test('existing $role data is read without any overwrite', () async {
      db.record = profileData(role);
      final before = Map<String, dynamic>.from(db.record!);
      final result = await service.loadProfile(user);
      expect(result.role, role);
      expect(result.fullName, 'Saved Profile Name');
      expect(db.record, before);
      expect(db.transactions, 0);
      expect(db.writes, isEmpty);
      expect(db.sources, [Source.server]);
    });
  }
  test(
    'concurrent owner provisioning is preserved by the transaction recheck',
    () async {
      db.beforeTransaction = () => db.record = profileData('owner');
      final result = await service.loadProfile(user);
      expect(result.role, 'owner');
      expect(db.writes, isEmpty);
      expect(db.record!['createdAt'], Timestamp(1234, 0));
    },
  );
  for (final code in [
    'permission-denied',
    'unavailable',
    'deadline-exceeded',
    'failed-precondition',
  ]) {
    test('$code is never interpreted as a missing profile', () async {
      db.failure = FirebaseException(plugin: 'cloud_firestore', code: code);
      await expectLater(
        service.loadProfile(user),
        throwsA(isA<FirebaseException>()),
      );
      expect(db.writes, isEmpty);
      expect(db.transactions, 0);
    });
  }
  test(
    'invalid existing role is rejected without repair or creation',
    () async {
      db.record = profileData('admin');
      await expectLater(
        service.loadProfile(user),
        throwsA(isA<FirebaseException>()),
      );
      expect(db.record!['role'], 'admin');
      expect(db.writes, isEmpty);
    },
  );
  test(
    'unverified anonymous and changed sessions cannot use a profile result',
    () async {
      for (final invalid in [
        ProfileUser(verified: false),
        ProfileUser(anonymous: true),
      ]) {
        await expectLater(
          service.loadProfile(invalid),
          throwsA(isA<FirebaseAuthException>()),
        );
      }
      expect(db.ids, isEmpty);
      db.record = profileData('owner');
      db.onRead = () => auth.currentUser = null;
      await expectLater(
        service.loadProfile(user),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(db.writes, isEmpty);
    },
  );

  Future<void> openGate(WidgetTester tester, StubProfiles profiles) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: RoleGate(user: user, profileService: profiles),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final role in ['customer', 'owner']) {
    testWidgets('$role resolves to exactly its interface with no extra route', (
      tester,
    ) async {
      final profiles = StubProfiles(role);
      await openGate(tester, profiles);
      expect(
        find.byType(CustomerLandingPage),
        role == 'customer' ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(OwnerDashboardPage),
        role == 'owner' ? findsOneWidget : findsNothing,
      );
      expect(profiles.calls, 1);
      expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
        isFalse,
      );
    });
  }
  for (final code in [
    'permission-denied',
    'unavailable',
    'invalid-role',
    'invalid-profile',
  ]) {
    testWidgets('$code blocks both interfaces and retry verifies again', (
      tester,
    ) async {
      final profiles = StubProfiles('owner')
        ..failure = FirebaseException(plugin: 'cloud_firestore', code: code);
      await openGate(tester, profiles);
      expect(find.byType(CustomerLandingPage), findsNothing);
      expect(find.byType(OwnerDashboardPage), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);
      profiles.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(OwnerDashboardPage), findsOneWidget);
      expect(profiles.calls, 2);
    });
  }
  testWidgets('invalid returned role fails closed at the UI gate too', (
    tester,
  ) async {
    await openGate(tester, StubProfiles('admin'));
    expect(find.byType(OwnerDashboardPage), findsNothing);
    expect(find.byType(CustomerLandingPage), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });
}
