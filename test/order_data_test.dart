import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/print_order.dart';

void main() {
  final data = {
    'service': 'Document Printing',
    'filename': 'thesis.docx',
    'status': 'Pending',
    'pickupAt': Timestamp.fromDate(DateTime(2030, 4, 9, 0, 5)),
    'paymentMethod': 'Pay at Shop',
    'paymentStatus': 'Payment due at pickup',
    'rate': 4,
    'total': null,
  };
  test('pending Word order shows only rate and correct local schedule', () {
    final order = PrintOrder.fromData('testOrderReference01', data);
    expect(order.amountLabel, '₱4.00/page');
    expect(order.pickup, '2030-04-09 · 00:05');
    expect(filterActiveOrders([order], 'Pending'), [order]);
    expect(searchCompletedOrders([order], ''), isEmpty);
  });
  test('paid picked up order leaves active list and is searchable', () {
    final order = PrintOrder.fromData('testOrderReference01', {
      ...data,
      'status': 'Picked Up',
      'total': 120,
      'paymentStatus': 'Paid at Shop',
    });
    expect(order.amountLabel, '₱120.00');
    expect(filterActiveOrders([order], 'All'), isEmpty);
    expect(searchCompletedOrders([order], 'THESIS'), [order]);
  });
}
