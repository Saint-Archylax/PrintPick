import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/customer_widgets.dart';

import 'owner_orders_test.dart' show fixture;
import 'widget_test.dart' show phoneSize;

void main() {
  for (final photo in [false, true]) {
    testWidgets('customer opens and returns from order photo=$photo', (
      tester,
    ) async {
      phoneSize(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final order = fixture(
        photo: photo,
        state: photo ? 'Picked Up' : 'Pending',
      ).order;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: OrderCard(order: order)),
          ),
        ),
      );
      await tester.tap(find.text(order.filename));
      await tester.pumpAndSettle();
      expect(find.text('Order Details'), findsOneWidget);
      expect(
        find.text(photo ? 'Mixed Package' : 'Awaiting count'),
        findsOneWidget,
      );
      expect(find.text(order.pickup), findsOneWidget);
      await tester.ensureVisible(find.text('Payment Information'));
      expect(
        find.text(photo ? '₱100.00' : 'Awaiting page count'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(OrderCard), findsOneWidget);
    });
  }
}
