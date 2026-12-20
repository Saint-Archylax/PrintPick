import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/owner_finance.dart';
import 'package:printpick/owner_orders.dart';

import 'owner_orders_test.dart' show fixture, openShop, tap;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

OwnerOrder payment(
  String id,
  DateTime date, {
  Map<String, dynamic> changes = const {},
}) => OwnerOrder(id, {
  ...fixture(photo: true, state: 'Picked Up').data,
  'paidAt': Timestamp.fromDate(date),
  ...changes,
});

void main() {
  setUpAll(loadAndroidFonts);
  final start = DateTime.utc(2023, 12, 31, 16);
  final sunday = payment('sun', start.subtract(const Duration(seconds: 1)));
  final monday = payment('mon', start);
  const online = {
    'paymentMethod': 'Online Payment',
    'paymentProvider': 'MariBank',
    'paymentStatus': 'Paid Online',
    'status': 'Printing',
    'total': 30,
  };

  test('Manila midnight starts Monday and January, retaining December', () {
    final before = SalesReport([
      sunday,
    ], start.subtract(const Duration(seconds: 1)));
    expect([before.daily, before.weekly, before.monthly], [100, 100, 100]);
    final empty = SalesReport([sunday], start);
    expect([empty.daily, empty.weekly, empty.monthly], [0, 0, 0]);
    expect(empty.past, {202312: 100});
    final first = SalesReport([sunday, monday], start);
    expect([first.daily, first.weekly, first.monthly], [100, 100, 100]);
    expect(first.recent, [monday, sunday]);
    final tuesday = SalesReport([
      sunday,
      monday,
    ], start.add(const Duration(days: 1)));
    expect([tuesday.daily, tuesday.weekly, tuesday.monthly], [0, 100, 100]);
  });

  test('week includes leap day across month boundary', () {
    final date = DateTime.utc(2024, 2, 29, 16);
    final report = SalesReport([
      payment('leap', date.subtract(const Duration(minutes: 1))),
      payment('march', date),
    ], date);
    expect([report.daily, report.weekly, report.monthly], [100, 200, 100]);
    expect(report.past, {202402: 100});
  });

  test('only dated, confirmed positive payments count once per order', () {
    final report = SalesReport([
      monday,
      fixture(photo: true, state: 'Picked Up'),
      for (final status in ['Printing', 'Ready for Pickup', 'Picked Up'])
        payment('same', start, changes: {...online, 'status': status}),
      for (final status in [
        'New Proof Required',
        'Awaiting Verification',
        'Payment due at pickup',
      ])
        payment(status, start, changes: {...online, 'paymentStatus': status}),
      payment('pending', start, changes: {...online, 'status': 'Pending'}),
      payment('unknown', start, changes: {'total': null}),
      payment('zero', start, changes: {'total': 0}),
      payment(
        'due',
        start,
        changes: {'paymentStatus': 'Payment due at pickup'},
      ),
    ], start);
    expect([report.daily, report.weekly, report.monthly], [130, 130, 130]);
    expect(report.undated, 1);
    expect(report.recent, hasLength(2));
  });

  test('only collection and online verification request server time', () {
    expect(fixture(photo: true).nextUpdate, isNot(contains('paidAt')));
    expect(
      fixture(photo: true, state: 'Ready for Pickup').nextUpdate!['paidAt'],
      isA<FieldValue>(),
    );
    final verify = OwnerOrder('proof', {
      ...fixture(photo: true).data,
      ...online,
      'status': 'Pending',
      'paymentStatus': 'Awaiting Verification',
      'proofUrl':
          'https://res.cloudinary.com/axoafxtn/image/upload/v1/test.png',
    });
    expect(verify.requestUpdate, isNot(contains('paidAt')));
    expect(verify.nextUpdate!['paidAt'], isA<FieldValue>());
    expect(
      payment('paid', start, changes: online).nextUpdate,
      isNot(contains('paidAt')),
    );
  });

  testWidgets('Finance grid, profile spacing and empty Sales Log alignment', (
    tester,
  ) async {
    phoneSize(tester, const Size(393, 873));
    final shop = await openShop(tester);
    shop.feed.add([fixture(photo: true, state: 'Picked Up')]);
    await tester.pumpAndSettle();
    final header = tester.getTopLeft(find.text('Shop Owner'));
    await tap(tester, 'Finance');
    final title = tester.getTopLeft(find.text('Finance Management'));
    Rect card(String label) => tester.getRect(
      find
          .ancestor(of: find.text(label), matching: find.byType(Container))
          .first,
    );
    final daily = card('Daily Income');
    final weekly = card('Weekly Income');
    final monthly = card('Monthly Income');
    final log = card('Sales Log');
    for (final rect in [weekly, monthly, log]) {
      expect(rect.size, daily.size);
    }
    expect(weekly.top, daily.top);
    expect(weekly.left, daily.right + 10);
    expect(monthly.left, daily.left);
    expect(monthly.top, daily.bottom + 10);
    expect(log.left, weekly.left);
    expect(log.top, monthly.top);
    expect(
      tester.getTopLeft(find.text('Recent Payments')).dy,
      greaterThan(log.bottom),
    );
    expect(find.textContaining('confirmation date excluded'), findsNothing);
    await tester.tapAt(log.bottomRight - const Offset(12, 12));
    await tester.pumpAndSettle();
    expect(
      find.text('No previous months with recorded sales.'),
      findsOneWidget,
    );
    expect(find.textContaining('confirmation date excluded'), findsNothing);
    expect(tester.getTopLeft(find.text('Sales Log')), title);
    expect(tester.getTopLeft(find.text('Shop Owner')), header);
    await tap(tester, 'Shop Owner');
    final menu = find.byType(AlertDialog);
    Finder item(String label) =>
        find.descendant(of: menu, matching: find.text(label));
    final receipt = tester.getRect(find.byIcon(Icons.receipt_long_outlined));
    final logout = tester.getRect(find.byIcon(Icons.logout));
    expect(receipt.left, logout.left);
    expect(receipt.size, logout.size);
    expect(
      tester.getCenter(item('Sales Log')).dy,
      closeTo(receipt.center.dy, 1),
    );
    expect(tester.getCenter(item('Logout')).dy, closeTo(logout.center.dy, 1));
    expect(tester.getTopLeft(item('Sales Log')).dx, receipt.right + 12);
    expect(tester.getTopLeft(item('Logout')).dx, logout.right + 12);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Finance updates live and profile opens past months newest first',
    (tester) async {
      phoneSize(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shop = await openShop(tester);
      shop.feed.add([]);
      await tester.pumpAndSettle();
      expect(find.text('Logout'), findsNothing);
      await tap(tester, 'Finance');
      expect(find.text('₱0.00'), findsNWidgets(3));
      shop.feed.add([
        sunday,
        monday,
        payment('now', DateTime.now(), changes: online),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('₱30.00'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
      await tap(tester, 'Home');
      await tap(tester, 'Shop Owner');
      await tap(tester, 'Sales Log');
      expect(
        tester.getTopLeft(find.text('January 2024')).dy,
        lessThan(tester.getTopLeft(find.text('December 2023')).dy),
      );
      expect(find.text('₱30.00'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
