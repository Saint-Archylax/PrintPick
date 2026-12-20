import 'package:cloud_firestore/cloud_firestore.dart';

import 'printing_draft.dart';

String orderLabel(String id) {
  if (id.length <= 8) return id;
  return 'ORD-${id.substring(0, 8).toUpperCase()}';
}

const activeStatuses = ['Pending', 'Printing', 'Ready for Pickup'];

class PrintOrder {
  const PrintOrder({
    required this.reference,
    this.details = const {},
    required this.filename,
    required this.service,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.price,
    this.rate,
    this.customerHidden = false,
    this.provider,
    this.customerUid,
    required this.pickup,
  });

  final Map<String, dynamic> details;
  final String? provider;
  final String? customerUid;
  bool get online => paymentMethod == 'Online Payment';
  bool get requiresProof =>
      online && status == 'Pending' && paymentStatus == 'New Proof Required';
  final bool customerHidden;
  final String reference;
  String get label => orderLabel(reference);
  final String filename;
  final String service;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double? price;
  final int? rate;

  factory PrintOrder.fromData(String id, Map<String, dynamic> data) {
    final date = (data['pickupAt'] as Timestamp).toDate().toLocal();
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return PrintOrder(
      reference: id,
      details: data,
      provider: data['paymentProvider'],
      customerUid: data['customerUid'],
      customerHidden: data['customerHidden'] == true,
      filename: data['filename'],
      service: data['service'],
      status: data['status'],
      paymentMethod: data['paymentMethod'],
      paymentStatus: data['paymentStatus'],
      price: (data['total'] as num?)?.toDouble(),
      rate: data['rate'],
      pickup: '${printingDate(date)} · $time',
    );
  }

  String get amountLabel => price == null
      ? '${printingMoney(rate!)}/page'
      : '₱${price!.toStringAsFixed(2)}';
  final String pickup;

  bool get fullyPaid =>
      paymentStatus == 'Paid Online' ||
      paymentStatus == 'Paid online' ||
      paymentStatus == 'Paid at Shop';
}

List<PrintOrder> filterActiveOrders(List<PrintOrder> orders, String status) {
  return orders
      .where(
        (order) =>
            activeStatuses.contains(order.status) &&
            (status == 'All' || order.status == status),
      )
      .toList();
}

List<PrintOrder> searchCompletedOrders(List<PrintOrder> orders, String query) {
  final search = query.trim().toLowerCase();
  return orders
      .where(
        (order) =>
            order.status == 'Picked Up' &&
            !order.customerHidden &&
            order.fullyPaid &&
            (order.filename.toLowerCase().contains(search) ||
                order.label.toLowerCase().contains(search) ||
                order.reference.toLowerCase().contains(search)),
      )
      .toList();
}
