import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/owner_dashboard.dart';
import 'package:printpick/owner_orders.dart';
import 'package:printpick/print_order.dart';

import 'customer_test.dart' show TestUser, TestOrders, pumpCustomer, navigate;
import 'widget_test.dart' show phoneSize, loadAndroidFonts;

OwnerOrder fixture({
  bool photo = false,
  String state = 'Pending',
  String id = 'order-1',
}) => OwnerOrder(id, {
  'customerUid': 'customer-test-000000000000001',
  'filename': photo ? 'portrait.jpg' : 'notes.docx',
  'format': photo ? 'jpg' : 'docx',
  'service': photo ? 'ID Picture Printing' : 'Document Printing',
  'status': state,
  'paymentMethod': 'Pay at Shop',
  'paymentStatus': state == 'Picked Up'
      ? 'Paid at Shop'
      : 'Payment due at pickup',
  'total': photo ? 100 : null,
  'quantity': 2,
  'rate': photo ? 50 : 4,
  'pickupAt': Timestamp.fromDate(DateTime(2040, 1, 1)),
  'file': {
    'secureUrl': photo
        ? 'https://res.cloudinary.com/axoafxtn/image/upload/v1/photo.jpg'
        : 'https://res.cloudinary.com/axoafxtn/raw/upload/v1/test.docx',
  },
  'printingType': 'Black & White',
  'paperSize': photo ? 'Photo Paper' : 'Long',
  'pageCount': null,
  'totalUnits': photo ? 8 : null,
  'pictureSize': 'Mixed Package',
  'oneByOne': 2,
  'twoByTwo': 2,
  'instructions': 'Separate copies',
});

class FakeShop extends OwnerOrders {
  FakeShop() : super('fixture-uid');
  final feed = StreamController<List<OwnerOrder>>();
  final detail = StreamController<OwnerOrder?>();
  OwnerOrder job = fixture();
  @override
  Future<String> customerName(String customerUid) async => 'Test Customer';
  @override
  Stream<List<OwnerOrder>> watch() => feed.stream;
  @override
  Stream<OwnerOrder?> watchOrder(String id) {
    detail.add(job);
    return detail.stream;
  }

  @override
  Future<void> requestProof(OwnerOrder current) async {
    job = OwnerOrder(current.order.reference, {
      ...current.data,
      ...current.requestUpdate!,
    });
    detail.add(job);
    feed.add([job]);
  }

  @override
  Future<void> update(OwnerOrder current, {String? pages}) async {
    final change = pages == null
        ? current.nextUpdate
        : current.pageUpdate(pages);
    job = OwnerOrder(current.order.reference, {...current.data, ...change!});
    detail.add(job);
    feed.add([job]);
  }
}

class CustomerFeed extends TestOrders {
  String? hidden;
  @override
  Future<void> hideCompleted(PrintOrder order) async {
    hidden = order.reference;
    feed.add([
      PrintOrder.fromData(order.reference, {
        ...fixture(photo: true, state: 'Picked Up').data,
        'customerHidden': true,
      }),
    ]);
  }

  final feed = StreamController<List<PrintOrder>>();
  @override
  Stream<List<PrintOrder>> watch(String uid) => feed.stream;
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<FakeShop> openShop(WidgetTester tester) async {
  final shop = FakeShop();
  addTearDown(() {
    shop.feed.close();
    shop.detail.close();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPrintPickTheme(),
      home: OwnerDashboardPage(
        user: TestUser(),
        fullName: 'Shop Owner',
        service: shop,
      ),
    ),
  );
  await tester.pump();
  return shop;
}

void main() {
  setUpAll(loadAndroidFonts);
  testWidgets('request replacement, verify once and collect no cash', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    final shop = await openShop(tester);
    shop.job = OwnerOrder('order-online', {
      ...fixture(photo: true).data,
      'paymentMethod': 'Online Payment',
      'paymentProvider': 'MariBank',
      'proofUrl':
          'https://res.cloudinary.com/axoafxtn/image/upload/v1/proof.jpg',
      'paymentStatus': 'Awaiting Verification',
    });
    shop.feed.add([shop.job]);
    await tester.pumpAndSettle();
    await tap(tester, 'portrait.jpg');
    expect(find.text('MariBank'), findsOneWidget);
    expect(
      find.text('Check whether the payment arrived in your account.'),
      findsOneWidget,
    );
    expect(find.byType(Image), findsAtLeastNWidgets(2));
    await tap(tester, 'Request New Proof');
    expect(shop.job.order.requiresProof, isTrue);
    expect(shop.job.nextUpdate, isNull);
    expect(find.text('Verify Payment & Start Printing'), findsNothing);
    shop.job = OwnerOrder('order-online', {
      ...shop.job.data,
      'proofUrl': 'https://res.cloudinary.com/axoafxtn/image/upload/v1/new.jpg',
      'paymentStatus': 'Awaiting Verification',
    });
    shop.detail.add(shop.job);
    await tester.pumpAndSettle();
    await tap(tester, 'Verify Payment & Start Printing');
    await tap(tester, 'Cancel');
    expect(shop.job.order.status, 'Pending');
    await tap(tester, 'Verify Payment & Start Printing');
    await tap(tester, 'Verify and start printing');
    expect(shop.job.order.status, 'Printing');
    expect(shop.job.order.paymentStatus, 'Paid Online');
    await tap(tester, 'Mark Ready for Pickup');
    await tap(tester, 'Mark Picked Up');
    expect(find.text('Confirm payment and pickup'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'Confirm pickup'));
    await tester.pumpAndSettle();
    expect(shop.job.order.paymentStatus, 'Paid Online');
    expect(shop.job.order.status, 'Picked Up');
    expect(searchCompletedOrders([shop.job.order], '').single, shop.job.order);
    expect(tester.takeException(), isNull);
  });

  test('unknown totals require a valid count before printing', () {
    final job = fixture();
    expect(job.nextUpdate, isNull);
    for (final value in [
      '',
      '0',
      '-2',
      '1.5',
      '0x10',
      'abc',
      '9223372036854775807',
    ]) {
      expect(job.pageUpdate(value), isNull);
    }
    expect(job.pageUpdate('5'), {
      'pageCount': 5,
      'totalUnits': 10,
      'total': 40,
    });
    expect(fixture(photo: true).pageUpdate('5'), isNull);
    expect(fixture(photo: true, state: 'Picked Up').nextUpdate, isNull);
    expect(fixture(photo: true, state: 'Invalid').nextUpdate, isNull);
    expect(job.fileUrl, isNotNull);
    job.data['file']['secureUrl'] =
        'https://res.cloudinary.com/other/raw/upload/example.pdf';
    expect(job.fileUrl, isNull);
  });

  testWidgets('dashboard loading, empty, error', (tester) async {
    final shop = await openShop(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    shop.feed.add([]);
    await tester.pumpAndSettle();
    expect(find.text('No orders yet.'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(4));
    shop.feed.addError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('open document, count, advance and confirm payment', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    final shop = await openShop(tester);
    const channel = MethodChannel('com.archyl.printpick/files');
    dynamic opened;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      opened = call.arguments;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    shop.feed.add([shop.job]);
    await tester.pumpAndSettle();
    expect(find.text('Test Customer'), findsOneWidget);
    await tap(tester, 'notes.docx');
    await tap(tester, 'Open Document');
    expect(opened, {'url': shop.job.fileUrl, 'format': 'docx'});
    expect(find.text('Test Customer'), findsOneWidget);
    expect(find.text(shop.job.customer), findsNothing);
    expect(find.text('Start Printing'), findsNothing);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(find.text('Enter a positive whole number.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text('₱40.00'), findsOneWidget);
    expect(find.text('5 × 2 = 10'), findsOneWidget);
    await tap(tester, 'Save Page Count');
    await tap(tester, 'Start Printing');
    expect(shop.job.order.status, 'Printing');
    await tap(tester, 'Mark Ready for Pickup');
    await tap(tester, 'Mark Picked Up');
    await tap(tester, 'Cancel');
    expect(shop.job.order.status, 'Ready for Pickup');
    await tap(tester, 'Mark Picked Up');
    await tap(tester, 'Confirm payment and pickup');
    expect(shop.job.order.status, 'Picked Up');
    expect(shop.job.order.paymentStatus, 'Paid at Shop');
    expect(find.text('Mark Picked Up'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'owner can still see a customer-hidden order and search by name',
    (tester) async {
      final shop = await openShop(tester);
      final job = OwnerOrder('order-42', {
        ...fixture(photo: true, state: 'Picked Up').data,
        'customerHidden': true,
      });
      shop.feed.add([job]);
      await tester.pumpAndSettle();
      expect(searchCompletedOrders([job.order], ''), isEmpty);
      await navigate(tester, 'Orders');
      await tap(tester, 'History');
      await tester.enterText(find.byType(TextField), 'test customer');
      await tester.pumpAndSettle();
      expect(find.text('portrait.jpg'), findsOneWidget);
      expect(find.text('Test Customer'), findsOneWidget);
      expect(find.textContaining(job.customer), findsNothing);
    },
  );

  testWidgets('filters and photo details at 320 with large text', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final shop = await openShop(tester);
    shop.job = fixture(photo: true, state: 'Printing', id: 'order-2');
    shop.feed.add([fixture(), shop.job]);
    await tester.pumpAndSettle();
    await tap(tester, 'Orders');
    await tap(tester, 'Printing');
    expect(find.text('notes.docx'), findsNothing);
    await tap(tester, 'portrait.jpg');
    expect(find.text('Mixed Package'), findsOneWidget);
    expect(find.text('Open Photo'), findsOneWidget);
    await tester.ensureVisible(find.text('Mark Ready for Pickup'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('orders tab keeps the entered search and its results', (
    tester,
  ) async {
    final shop = await openShop(tester);
    shop.feed.add([fixture(), fixture(photo: true, id: 'order-2')]);
    await tester.pumpAndSettle();
    await tap(tester, 'View all');
    await tester.enterText(find.byType(TextField), 'NOTES');
    await tester.pumpAndSettle();
    await navigate(tester, 'Orders');
    expect(find.text('notes.docx'), findsOneWidget);
    expect(find.text('portrait.jpg'), findsNothing);
  });

  testWidgets(
    'owner separates completed orders and keeps matching labels distinct',
    (tester) async {
      final shop = await openShop(tester);
      const a = 'abcd1234abcdefgh1234';
      const b = 'abcd1234abcdefgh5678';
      shop.feed.add([fixture(id: a), fixture(id: b, photo: true)]);
      await tester.pumpAndSettle();
      await tap(tester, 'View all');
      await tester.enterText(find.byType(TextField), 'ORD-ABCD1234');
      await tester.pumpAndSettle();
      expect(find.text('notes.docx'), findsOneWidget);
      expect(find.text('portrait.jpg'), findsOneWidget);
      shop.feed.add([
        fixture(id: a),
        fixture(id: b, photo: true, state: 'Picked Up'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('portrait.jpg'), findsNothing);
      await tap(tester, 'History');
      expect(find.text('portrait.jpg'), findsOneWidget);
      expect(find.text('notes.docx'), findsNothing);
      expect(find.text('Paid at Shop'), findsOneWidget);
      expect(find.text(b), findsNothing);
      await navigate(tester, 'Orders');
      expect(find.text('portrait.jpg'), findsNothing);
    },
  );

  testWidgets('online customer follows proof requests and paid pickup', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final service = CustomerFeed();
    addTearDown(() => service.feed.close());
    service.feed.add([]);
    await pumpCustomer(tester, service: service);
    await navigate(tester, 'Orders');
    for (final step in [
      ['Pending', 'Awaiting Verification'],
      ['Pending', 'New Proof Required'],
      ['Pending', 'Awaiting Verification'],
      ['Printing', 'Paid Online'],
      ['Ready for Pickup', 'Paid Online'],
      ['Picked Up', 'Paid Online'],
    ]) {
      final data = {
        ...fixture(photo: true, state: step.first).data,
        'paymentMethod': 'Online Payment',
        'paymentProvider': 'MariBank',
        'paymentStatus': step.last,
      };
      service.feed.add([PrintOrder.fromData('online-test-id', data)]);
      await tester.pumpAndSettle();
      expect(
        find.text('Send New Proof'),
        step.last == 'New Proof Required' ? findsOneWidget : findsNothing,
      );
      if (step.first != 'Picked Up') {
        expect(find.text(step.last), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
    expect(find.text('portrait.jpg'), findsNothing);
    await navigate(tester, 'History');
    expect(find.text('Paid Online'), findsOneWidget);
    expect(find.text('Paid at Shop'), findsNothing);
  });

  testWidgets('customer stream moves paid pickup to history', (tester) async {
    final service = CustomerFeed();
    addTearDown(() => service.feed.close());
    service.feed.add([]);
    await pumpCustomer(tester, service: service);
    await navigate(tester, 'Orders');
    for (final state in orderSteps) {
      service.feed.add([fixture(photo: true, state: state).order]);
      await tester.pumpAndSettle();
      expect(
        find.text('portrait.jpg'),
        state == 'Picked Up' ? findsNothing : findsOneWidget,
      );
    }
    await navigate(tester, 'History');
    expect(find.text('portrait.jpg'), findsOneWidget);
    expect(find.text('Paid at Shop'), findsOneWidget);
    await tap(tester, 'Remove from History');
    await tap(tester, 'Cancel');
    expect(service.hidden, isNull);
    await tap(tester, 'Remove from History');
    await tap(tester, 'Remove');
    expect(service.hidden, 'order-1');
    expect(find.text('portrait.jpg'), findsNothing);
  });
}
