import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/customer_widgets.dart';
import 'package:printpick/print_order.dart';

import 'order_fixtures.dart';

import 'customer_test.dart' show pumpCustomer, navigate, TestUser;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

void main() {
  setUpAll(loadAndroidFonts);
  testWidgets('home readability revision and absent footer are reflected', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await pumpCustomer(tester);
    expect(tester.widget<Text>(find.text('Archyl Ymbol')).style!.fontSize, 16);
    expect(tester.widget<Text>(find.text('Student')).style!.fontSize, 13);
    expect(
      tester.widget<Text>(find.text('Ready to print?')).style!.fontSize,
      16,
    );
    expect(
      tester.widget<Text>(find.text('Start a Printing Order')).style!.fontSize,
      18,
    );
    expect(
      tester
          .widget<Text>(
            find.text('Print your documents and ID pictures conveniently.'),
          )
          .style!
          .fontSize,
      15,
    );
    expect(tester.widget<Text>(find.text('Active Orders')).style!.fontSize, 19);
    expect(
      tester.widget<Text>(find.text('Research Paper.docx')).style!.fontSize,
      16,
    );
    expect(find.textContaining('Demo orders and rates.'), findsNothing);
    expect(
      tester
          .getSize(
            find
                .ancestor(
                  of: find.text('View all'),
                  matching: find.byType(InkWell),
                )
                .first,
          )
          .height,
      greaterThanOrEqualTo(44),
    );
  });
  testWidgets(
    'updated regular card styles and short payment labels preserve data',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await pumpCustomer(tester);
      await navigate(tester, 'Orders');
      expect(tester.widget<Text>(find.text('My Orders')).style!.fontSize, 25);
      expect(
        tester.widget<Text>(find.text('Assignment.pdf')).style!.fontSize,
        16,
      );
      expect(tester.widget<Text>(find.text('REF-0012')).style!.fontSize, 13);
      expect(tester.widget<Text>(find.text('3 orders')).style!.fontSize, 16);
      expect(find.text('GCash'), findsOneWidget);
      expect(find.text('GCash · Online Payment'), findsNothing);
      expect(activeSampleOrders.first.paymentMethod, 'GCash · Online Payment');
      await navigate(tester, 'History');
      expect(find.text('3 orders'), findsOneWidget);
      expect(completedSampleOrders.length, 3);
      expect(
        tester.widget<TextField>(find.byType(TextField)).style!.fontSize,
        15,
      );
    },
  );
  testWidgets(
    'larger data and system text remain scrollable without overflow',
    (tester) async {
      phoneSize(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpCustomer(
        tester,
        user: TestUser(displayName: 'A very long authenticated customer name'),
      );
      expect(tester.takeException(), isNull);
      await navigate(tester, 'Orders');
      await tester.ensureVisible(find.text('Dec 7, 3:30 PM'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await navigate(tester, 'History');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Dec 4, 3:00 PM'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('large amounts and filenames expand the card', (tester) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: const [
              OrderCard(
                order: PrintOrder(
                  reference: 'REF-TEST',
                  filename: 'A very long research paper filename with additional words.docx',
                  service: 'Document Printing',
                  status: 'Ready for Pickup',
                  paymentMethod: 'Pay at Shop',
                  paymentStatus: 'Payment due at pickup',
                  price: 9999999.99,
                  pickup: 'Dec 8, 1:00 PM',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
