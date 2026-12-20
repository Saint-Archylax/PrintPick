import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'print_order.dart';

const orderSteps = [...activeStatuses, 'Picked Up'];

class OwnerOrder {
  OwnerOrder(String id, this.data) : order = PrintOrder.fromData(id, data);

  final PrintOrder order;
  final Map<String, dynamic> data;
  bool get picture => order.service == 'ID Picture Printing';
  int get quantity => data['quantity'];
  String get customer => data['customerUid'];
  bool get needsCount =>
      !picture && data['pageCount'] == null && order.status == 'Pending';

  String? get fileUrl {
    final url = data['file']['secureUrl'];
    final type = picture ? 'image' : 'raw';
    if (url is! String ||
        url.contains('..') ||
        !RegExp(
          '^https://res[.]cloudinary[.]com/axoafxtn/$type/upload/[a-zA-Z0-9_./-]+\$',
        ).hasMatch(url)) {
      return null;
    }
    return url;
  }

  Map<String, dynamic>? pageUpdate(String value) {
    final count = int.tryParse(value.trim());
    if (!needsCount ||
        count == null ||
        count < 1 ||
        !RegExp(r'^[0-9]+$').hasMatch(value.trim())) {
      return null;
    }
    final units = count * quantity;
    final amount = units * order.rate!;
    if (units <= 0 ||
        units ~/ quantity != count ||
        amount <= 0 ||
        amount ~/ units != order.rate) {
      return null;
    }
    return {'pageCount': count, 'totalUnits': units, 'total': amount};
  }

  String? get proofUrl {
    final url = data['proofUrl'];
    if (url is String &&
        !url.contains('..') &&
        RegExp(
          r'^https://res[.]cloudinary[.]com/axoafxtn/image/upload/[a-zA-Z0-9_./-]+$',
        ).hasMatch(url)) {
      return url;
    }
    return null;
  }

  bool get awaiting =>
      order.online &&
      order.status == 'Pending' &&
      order.paymentStatus == 'Awaiting Verification' &&
      order.price != null &&
      order.price! > 0;

  Map<String, dynamic>? get requestUpdate =>
      awaiting ? {'paymentStatus': 'New Proof Required'} : null;

  Map<String, dynamic>? get nextUpdate {
    final stage = orderSteps.indexOf(order.status);
    if (stage < 0 ||
        stage >= orderSteps.length - 1 ||
        needsCount ||
        order.price == null ||
        order.price! <= 0) {
      return null;
    }
    final next = orderSteps[stage + 1];
    if (order.online) {
      if (awaiting && proofUrl != null) {
        return {
          'status': 'Printing',
          'paymentStatus': 'Paid Online',
          'paidAt': FieldValue.serverTimestamp(),
        };
      }
      if (stage == 0 || order.paymentStatus != 'Paid Online') return null;
      return {'status': next};
    }
    if (order.paymentMethod != 'Pay at Shop' ||
        order.paymentStatus != 'Payment due at pickup') {
      return null;
    }
    return {
      'status': next,
      if (next == 'Picked Up') ...{
        'paymentStatus': 'Paid at Shop',
        'paidAt': FieldValue.serverTimestamp(),
      },
    };
  }
}

class OwnerOrders {
  OwnerOrders(this.uid);
  final String uid;

  CollectionReference<Map<String, dynamic>> get orders {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null ||
        user.uid != uid ||
        !user.emailVerified ||
        user.isAnonymous) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
    return FirebaseFirestore.instance.collection('orders');
  }

  Future<String> customerName(String customerUid) async {
    if (customerUid.isEmpty || customerUid.contains('/')) {
      return 'Name unavailable';
    }
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(customerUid)
          .get(const GetOptions(source: Source.server));
      final data = profile.data();
      final name = data?['fullName'];
      if (data?['role'] == 'customer' &&
          name is String &&
          name.trim().isNotEmpty) {
        return name.trim();
      }
    } on FirebaseException {
      return 'Name unavailable';
    }
    return 'Name unavailable';
  }

  Stream<List<OwnerOrder>> watch() {
    try {
      return orders
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => OwnerOrder(doc.id, doc.data()))
                .toList(),
          );
    } on FirebaseException catch (error) {
      return Stream.error(error);
    }
  }

  Stream<OwnerOrder?> watchOrder(String id) {
    try {
      return orders
          .doc(id)
          .snapshots()
          .map((doc) => doc.exists ? OwnerOrder(doc.id, doc.data()!) : null);
    } on FirebaseException catch (error) {
      return Stream.error(error);
    }
  }

  Future<void> requestProof(OwnerOrder job) async {
    final changes = job.requestUpdate;
    if (changes == null) {
      throw const FormatException('Check the payment status.');
    }
    await orders.doc(job.order.reference).update(changes);
  }

  Future<void> update(OwnerOrder job, {String? pages}) async {
    final changes = pages == null ? job.nextUpdate : job.pageUpdate(pages);
    if (changes == null) {
      throw const FormatException('Check the order and try again.');
    }
    await orders.doc(job.order.reference).update(changes);
  }
}
