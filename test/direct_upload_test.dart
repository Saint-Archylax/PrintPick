import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:printpick/local_print_file.dart';
import 'package:printpick/order_service.dart';
import 'package:printpick/print_order.dart';
import 'package:printpick/printing_draft.dart';

import 'role_integration_test.dart'
    show
        ProfileAuth,
        ProfileUser,
        ProfileCollection,
        ProfileReference,
        ProfileDatabase;

class OrderDatabase extends ProfileDatabase {
  @override
  OrderCollection collection(String path) {
    expect(path, 'orders');
    return OrderCollection(this);
  }
}

//ignore: subtype_of_sealed_class
class OrderCollection extends ProfileCollection {
  OrderCollection(super.db);
  @override
  OrderReference doc([String? path]) {
    db.ids.add(path ?? 'generated');
    return OrderReference(db);
  }
}

//ignore: subtype_of_sealed_class
class OrderReference extends ProfileReference {
  OrderReference(super.db);
  @override
  String get id => 'testOrderReference01';
  @override
  Future<void> update(Map<Object, Object?> data) async {
    if (db.failure != null) throw db.failure!;
    db.writes.add(Map<String, dynamic>.from(data));
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    if (db.failure != null) throw db.failure!;
    db.writes.add(data);
  }
}

void main() {
  final service = OrderService(cloudName: 'school', preset: 'fixture_preset');
  late Directory temp;
  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('printpick-demo-');
  });
  tearDownAll(() async => temp.delete(recursive: true));

  for (final bank in ['GCash', 'MariBank']) {
    test('$bank fictional payment, retry and replacement', () async {
      final db = OrderDatabase();
      final session = ProfileAuth(ProfileUser());
      final orders = OrderService(
        auth: session,
        database: db,
        cloudName: 'axoafxtn',
        preset: 'fixture_preset',
      );
      final file = await File('${temp.path}/test.png').writeAsString('fixture');
      final photo = LocalPrintFile(
        file: file,
        name: 'test.png',
        format: 'PNG',
        size: 7,
      );
      final draft = PrintingDraft(file: photo, picture: true)
        ..quantity = 2
        ..pickupDate = DateTime(2040)
        ..pickupTime = const TimeOfDay(hour: 7, minute: 45)
        ..choosePayment(true, bank: bank);
      draft.proof.select(photo);
      await expectLater(orders.submit(draft), throwsFormatException);
      expect(db.ids, isEmpty);
      draft.proof.confirmed = true;
      int uploads = 0;
      final mock = MockClient((request) async {
        uploads++;
        return http.Response(
          jsonEncode({
            'resource_type': 'image',
            'type': 'upload',
            'public_id': 'proof$uploads',
            'secure_url':
                'https://res.cloudinary.com/axoafxtn/image/upload/v1/proof$uploads.png',
            'bytes': 7,
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        db.failure = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
        await expectLater(orders.submit(draft), throwsFormatException);
        db.failure = null;
        final id = await orders.submit(draft);
        expect(uploads, 2);
        expect(db.ids.where((e) => e == 'generated').length, 1);
        final data = db.writes.single;
        expect(data['paymentProvider'], bank);
        expect(data['total'], 80);
        expect(data['status'], 'Pending');
        expect(data['paymentStatus'], 'Awaiting Verification');
        expect(data['proofUrl'], endsWith('proof2.png'));
        final replacement = PaymentProof()
          ..select(photo)
          ..confirmed = true;
        final pending = PrintOrder.fromData(id, data);
        await expectLater(
          orders.replaceProof(pending, replacement),
          throwsFormatException,
        );
        final requested = PrintOrder.fromData(id, {
          ...data,
          'paymentStatus': 'New Proof Required',
        });
        final foreign = PrintOrder.fromData(id, {
          ...data,
          'customerUid': 'another',
          'paymentStatus': 'New Proof Required',
        });
        await expectLater(
          orders.replaceProof(foreign, replacement),
          throwsFormatException,
        );
        expect(uploads, 2);
        db.failure = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        );
        await expectLater(
          orders.replaceProof(requested, replacement),
          throwsA(isA<FirebaseException>()),
        );
        db.failure = null;
        await orders.replaceProof(requested, replacement);
        expect(uploads, 3);
        expect(db.writes.last, {
          'proofUrl': endsWith('proof3.png'),
          'paymentStatus': 'Awaiting Verification',
        });
        draft.quantity = 3;
        expect(draft.paymentError, isNotNull);
      }, () => mock);
    });
  }

  test('failed write retries with one upload and the same order ID', () async {
    final db = OrderDatabase();
    final session = ProfileAuth(ProfileUser());
    final orders = OrderService(
      auth: session,
      database: db,
      cloudName: 'school',
      preset: 'fixture_preset',
    );
    final file = await File('${temp.path}/retry.pdf').writeAsString('fixture');
    final draft =
        PrintingDraft(
            picture: false,
            file: LocalPrintFile(
              file: file,
              name: 'retry.pdf',
              format: 'PDF',
              size: 7,
            ),
          )
          ..pickupDate = DateTime(2040)
          ..pickupTime = const TimeOfDay(hour: 12, minute: 0);
    int uploads = 0;
    final mock = MockClient((request) async {
      uploads++;
      return http.Response(
        jsonEncode({
          'resource_type': 'raw',
          'type': 'upload',
          'secure_url':
              'https://res.cloudinary.com/school/raw/upload/v1/document.pdf',
          'public_id': 'document.pdf',
          'bytes': 7,
        }),
        200,
      );
    });
    db.failure = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
    await http.runWithClient(() async {
      await expectLater(orders.submit(draft), throwsFormatException);
      expect(db.writes, isEmpty);
      db.failure = null;
      expect(await orders.submit(draft), 'testOrderReference01');
    }, () => mock);
    expect(uploads, 1);
    expect(db.ids, [
      'generated',
      'testOrderReference01',
      'testOrderReference01',
    ]);
    expect(db.writes.single['customerUid'], 'fixture-uid');
    expect(db.writes.single['status'], 'Pending');
    session.currentUser = ProfileUser(verified: false);
    await expectLater(orders.submit(draft), throwsFormatException);
    expect(db.writes.length, 1);
  });

  for (final ext in ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png']) {
    test('unsigned $ext request and Firestore data', () async {
      final photo = ['jpg', 'jpeg', 'png'].contains(ext);
      final type = photo ? 'image' : 'raw';
      final file = await File('${temp.path}/fictional.$ext')
          .writeAsString('synthetic fixture');
      final draft =
          PrintingDraft(
              picture: photo,
              file: LocalPrintFile(
                file: file,
                name: 'fictional.$ext',
                format: ext.toUpperCase(),
                size: await file.length(),
                pageCount: ext == 'pdf' ? 3 : null,
              ),
            )
            ..customerUid = 'fixture-uid'
            ..quantity = 2
            ..pickupDate = DateTime(2040, 1, 2)
            ..pickupTime = const TimeOfDay(hour: 0, minute: 0);
      final url =
          'https://res.cloudinary.com/school/$type/upload/v1/random.$ext';
      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.cloudinary.com/v1_1/school/$type/upload',
        );
        expect(request.method, 'POST');
        expect(request.headers.containsKey('Authorization'), isFalse);
        final body = utf8.decode(request.bodyBytes);
        expect(body, contains('upload_preset'));
        expect(body, contains('fixture_preset'));
        expect(body, contains('filename="sample.$ext"'));
        expect(body, contains('synthetic fixture'));
        expect(body, isNot(contains('fictional')));
        expect(body, isNot(contains('fixture-uid')));
        return http.Response(
          jsonEncode({
            'resource_type': type,
            'type': 'upload',
            'secure_url': url,
            'public_id': photo ? 'random' : 'random.$ext',
            'bytes': draft.file.size,
          }),
          200,
        );
      });
      draft.uploadedFile = await http.runWithClient(
        () => service.upload(draft),
        () => client,
      );
      final data = service.orderData(draft);
      expect(data['customerUid'], 'fixture-uid');
      expect(data['file']['secureUrl'], url);
      expect(data['file']['resourceType'], type);
      expect(data['status'], 'Pending');
      expect(data['paymentStatus'], 'Payment due at pickup');
      expect(
        data['total'],
        photo
            ? 80
            : ext == 'pdf'
            ? 18
            : null,
      );
      expect(data['createdAt'], isNotNull);
    });
  }

  test(
    'upload refuses missing configuration, oversize and failed responses',
    () async {
      final file = await File('${temp.path}/test.pdf').writeAsString('fixture');
      final draft = PrintingDraft(
        picture: false,
        file: LocalPrintFile(
          file: file,
          name: 'test.pdf',
          format: 'PDF',
          size: 7,
        ),
      );
      await expectLater(
        OrderService(cloudName: '', preset: '').upload(draft),
        throwsFormatException,
      );
      for (final code in [400, 413, 500, 200]) {
        await expectLater(
          http.runWithClient(
            () => service.upload(draft),
            () => MockClient((_) async => http.Response('{}', code)),
          ),
          throwsFormatException,
        );
      }
      draft.file = LocalPrintFile(
        file: file,
        name: 'test.pdf',
        format: 'PDF',
        size: 10485761,
      );
      await expectLater(service.upload(draft), throwsFormatException);
    },
  );
}
