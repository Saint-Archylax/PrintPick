import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/customer_widgets.dart';
import 'package:printpick/history.dart';
import 'package:printpick/landing.dart';
import 'package:printpick/main.dart';
import 'package:printpick/orders.dart';
import 'package:printpick/role_gate.dart';
import 'package:printpick/print_order.dart';
import 'package:printpick/order_service.dart';
import 'package:printpick/printing_draft.dart';

import 'order_fixtures.dart';

import 'package:printpick/welcome.dart';

import 'widget_test.dart' show loadAndroidFonts, phoneSize;

class TestUser extends Fake implements User {
  TestUser({this.displayName, this.email, this.photoURL});
  @override
  String get uid => 'fixture-uid';
  @override
  bool get emailVerified => true;
  @override
  bool get isAnonymous => false;
  @override
  final String? displayName;
  @override
  final String? email;
  @override
  final String? photoURL;
}

class TestOrders extends OrderService {
  int submissions = 0;
  bool fail = false;
  @override
  Stream<List<PrintOrder>> watch(String uid) => Stream.value([
    activeSampleOrders[1],
    activeSampleOrders[0],
    activeSampleOrders[2],
    ...completedSampleOrders,
  ]);
  @override
  Future<String> submit(PrintingDraft draft) async {
    submissions++;
    if (fail) {
      throw const FormatException(
        'Upload failed. Check your file and try again.',
      );
    }
    return 'testOrderReference01';
  }
}

Future<void> pumpCustomer(
  WidgetTester tester, {
  User? user,
  OrderService? service,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildPrintPickTheme(),
      home: CustomerLandingPage(
        service: service ?? TestOrders(),
        user:
            user ??
            TestUser(
              displayName: 'Archyl Ymbol',
              email: 'fixture@example.invalid',
            ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> navigate(WidgetTester tester, String label) async {
  await tester.tap(
    label == 'View all'
        ? find.text(label)
        : find.widgetWithText(TextButton, label),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAndroidFonts);

  test('names come from Firebase user data with safe fallbacks', () {
    expect(
      customerName(TestUser(displayName: ' Archyl Ymbol ')),
      'Archyl Ymbol',
    );
    expect(
      customerFirstName(TestUser(displayName: ' Archyl Ymbol ')),
      'Archyl',
    );
    expect(
      customerName(TestUser(email: 'student@example.invalid')),
      'student@example.invalid',
    );
    expect(customerName(TestUser()), 'Customer');
    expect(
      customerFirstName(TestUser(email: 'student@example.invalid')),
      'Customer',
    );
  });

  test('sample lifecycle and payments stay separate', () {
    expect(filterActiveOrders(activeSampleOrders, 'All').length, 3);
    expect(
      filterActiveOrders(activeSampleOrders, 'Pending').single.reference,
      'REF-0013',
    );
    expect(
      filterActiveOrders(activeSampleOrders, 'Printing').single.reference,
      'REF-0012',
    );
    expect(
      filterActiveOrders(
        activeSampleOrders,
        'Ready for Pickup',
      ).single.reference,
      'REF-0014',
    );
    expect(filterActiveOrders(activeSampleOrders, 'unknown'), isEmpty);
    expect(
      searchCompletedOrders([
        ...activeSampleOrders,
        ...completedSampleOrders,
      ], '').length,
      3,
    );
    expect(
      searchCompletedOrders(
        completedSampleOrders,
        'LABORATORY',
      ).single.reference,
      'REF-0011',
    );
    expect(
      searchCompletedOrders(
        completedSampleOrders,
        ' ref-0010 ',
      ).single.filename,
      'Project Proposal.docx',
    );
    expect(completedSampleOrders.last.pickup, 'Dec 4, 3:00 PM');
  });

  testWidgets('home shows one shared active order and navigation works', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(tester);
    expect(find.text('Welcome back, Archyl!'), findsOneWidget);
    expect(find.byType(OrderCard), findsOneWidget);
    expect(
      tester.widget<OrderCard>(find.byType(OrderCard)).order,
      same(activeSampleOrders[1]),
    );
    await navigate(tester, 'View all');
    expect(find.byType(OrdersPage), findsOneWidget);
    expect(find.text('3 orders'), findsOneWidget);
    await navigate(tester, 'History');
    expect(find.byType(HistoryPage), findsOneWidget);
    await navigate(tester, 'Home');
    expect(find.text('Welcome back, Archyl!'), findsOneWidget);
    final home = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Home'),
    );
    expect(home.style!.foregroundColor!.resolve({}), tealColor);
  });

  for (final status in ['All', 'Pending', 'Printing', 'Ready for Pickup']) {
    testWidgets('status filter $status updates records and count', (
      tester,
    ) async {
      phoneSize(tester, const Size(360, 800));
      await pumpCustomer(tester);
      await navigate(tester, 'Orders');
      await navigate(tester, status);
      expect(find.byType(OrderCard), findsNWidgets(status == 'All' ? 3 : 1));
      expect(
        find.text(status == 'All' ? '3 orders' : '1 order'),
        findsOneWidget,
      );
      for (final element in find.byType(OrderCard).evaluate()) {
        final order = (element.widget as OrderCard).order;
        expect(status == 'All' || order.status == status, isTrue);
      }
    });
  }

  testWidgets('history searches filename and ref without case sensitivity', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(tester);
    await navigate(tester, 'History');
    for (final entry in {
      'LABORATORY': 'REF-0011',
      'ref-0010': 'REF-0010',
      'ID_picture': 'REF-0009',
    }.entries) {
      await tester.enterText(find.byType(TextField), entry.key);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('1 order'), findsOneWidget);
    }
    await tester.enterText(find.byType(TextField), 'nothing matches');
    await tester.pumpAndSettle();
    expect(find.text('0 orders'), findsOneWidget);
    expect(find.text('No completed orders match your search.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('3 orders'), findsOneWidget);
  });

  testWidgets('empty active list has a clear empty state', (tester) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: OrdersPage(orders: [])),
      ),
    );
    expect(find.text('0 orders'), findsOneWidget);
    expect(find.text('No active orders match this filter.'), findsOneWidget);
  });

  testWidgets('menu overlays home and dismisses outside or with back', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(tester);
    await tester.tap(find.text('Archyl Ymbol'));
    await tester.pumpAndSettle();
    for (final label in [
      'My Profile',
      'Account Settings',
      'About PrintPick',
      'Logout',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    final homePosition = tester.getTopLeft(find.text('Welcome back, Archyl!'));
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.getTopLeft(find.text('Welcome back, Archyl!')), homePosition);
    await tester.tap(find.text('Archyl Ymbol'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.text('Archyl Ymbol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archyl Ymbol'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('profile placeholders and about dialog keep their scope', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(tester);
    await tester.tap(find.text('Archyl Ymbol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Profile is currently unavailable.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.text('Archyl Ymbol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About PrintPick'));
    await tester.pumpAndSettle();
    expect(find.textContaining('example records'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Printing Order'));
    await tester.pumpAndSettle();
    expect(find.text('New Printing Order'), findsOneWidget);
  });

  testWidgets('login route result requires role verification before access', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pop(TestUser(displayName: 'Route Fixture'));
    await tester.pumpAndSettle();
    expect(find.byType(RoleGate), findsOneWidget);
    expect(find.byType(CustomerLandingPage), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);
  });

  for (final size in [const Size(360, 800), const Size(320, 568)]) {
    testWidgets('cards and fixed navigation remain accessible at $size', (
      tester,
    ) async {
      phoneSize(tester, size);
      await pumpCustomer(
        tester,
        user: TestUser(
          displayName: 'A Very Long Customer Display Name For Layout',
        ),
      );
      expect(tester.takeException(), isNull);
      await navigate(tester, 'Orders');
      final navY = tester
          .getTopLeft(find.widgetWithText(TextButton, 'History'))
          .dy;
      await tester.drag(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is ListView && widget.scrollDirection == Axis.vertical,
            )
            .first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomRight(find.text('Dec 7, 3:30 PM')).dy,
        lessThan(navY),
      );
      await navigate(tester, 'History');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.drag(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is ListView && widget.scrollDirection == Axis.vertical,
            )
            .first,
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      final bottom = tester
          .getTopLeft(find.widgetWithText(TextButton, 'History'))
          .dy;
      expect(
        tester.getBottomRight(find.text('Dec 4, 3:00 PM')).dy,
        lessThan(bottom),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('long filename wraps without hiding order information', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: ListView(
            children: [
              OrderCard(
                order: PrintOrder(
                  reference: 'REF-TEST',
                  filename: 'A long research paper filename with multiple words and a final document extension.docx',
                  service: 'Document Printing',
                  status: 'Printing',
                  paymentMethod: 'Pay at Shop',
                  paymentStatus: 'Payment due at pickup',
                  price: 150,
                  pickup: 'Dec 8, 1:00 PM',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('REF-TEST'), findsOneWidget);
  });
  testWidgets('large text and keyboard can scroll the entire customer view', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpCustomer(tester);
    await navigate(tester, 'History');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Dec 4, 3:00 PM'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await navigate(tester, 'Orders');
    await tester.scrollUntilVisible(
      find.text('Dec 7, 3:30 PM'),
      180,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unavailable profile photo falls back to the default avatar', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(
      tester,
      user: TestUser(photoURL: 'https://example.invalid/avatar.png'),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.person), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
