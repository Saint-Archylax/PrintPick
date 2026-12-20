import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'print_order.dart';
import 'local_print_file.dart';
import 'printing_draft.dart';

class OrderService {
  OrderService({
    this.auth,
    this.database,
    this.cloudName = const String.fromEnvironment('CLOUDINARY_CLOUD_NAME'),
    this.preset = const String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET'),
  });

  final FirebaseAuth? auth;
  final FirebaseFirestore? database;
  final String cloudName;
  final String preset;

  Stream<List<PrintOrder>> watch(String uid) {
    try {
      return (database ?? FirebaseFirestore.instance)
          .collection('orders')
          .where('customerUid', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => PrintOrder.fromData(doc.id, doc.data()))
                .toList(),
          );
    } on FirebaseException catch (error) {
      return Stream.error(error);
    }
  }

  Future<void> hideCompleted(PrintOrder order) async {
    if (order.status != 'Picked Up' || order.customerHidden) {
      throw const FormatException('Only completed orders can be removed.');
    }
    await (database ?? FirebaseFirestore.instance)
        .collection('orders')
        .doc(order.reference)
        .update({'customerHidden': true});
  }

  Future<Map<String, String>> upload(PrintingDraft draft) =>
      uploadFile(draft.file, draft.picture);

  Future<String> uploadProof(PaymentProof proof) async {
    final photo = proof.photo;
    if (!proof.ready ||
        photo == null ||
        !['JPG', 'JPEG', 'PNG'].contains(photo.format) ||
        photo.size < 1) {
      throw const FormatException('Confirm a fictional JPG or PNG receipt.');
    }
    if (proof.uploadedUrl == null) {
      final uploaded = await uploadFile(photo, true);
      proof.uploadedUrl = uploaded['secureUrl'];
    }
    return proof.uploadedUrl!;
  }

  Future<void> replaceProof(PrintOrder order, PaymentProof proof) async {
    final session = auth ?? FirebaseAuth.instance;
    final user = session.currentUser;
    if (!order.requiresProof ||
        user == null ||
        !user.emailVerified ||
        user.uid != order.customerUid) {
      throw const FormatException(
        'Only the customer can replace requested proof.',
      );
    }
    final url = await uploadProof(proof);
    if (session.currentUser?.uid != user.uid) {
      throw const FormatException('Please log in again.');
    }
    await (database ?? FirebaseFirestore.instance)
        .collection('orders')
        .doc(order.reference)
        .update({'proofUrl': url, 'paymentStatus': 'Awaiting Verification'});
  }

  Future<Map<String, String>> uploadFile(
    LocalPrintFile file,
    bool picture,
  ) async {
    if (cloudName.isEmpty || preset.isEmpty) {
      throw const FormatException(
        'Cloudinary is not configured for this demo.',
      );
    }

    if (file.size > 10 * 1024 * 1024) {
      throw const FormatException('Choose a file up to 10 MiB.');
    }
    final type = picture ? 'image' : 'raw';
    final extension = file.format.toLowerCase();
    final request = http.MultipartRequest(
      'POST',
      Uri.https('api.cloudinary.com', '/v1_1/$cloudName/$type/upload'),
    );
    request.followRedirects = false;
    request.fields['upload_preset'] = preset;
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        file.file.path,
        filename: 'sample.$extension',
      ),
    );

    final http.Response response;
    try {
      response = await http.Response.fromStream(await request.send());
    } on http.ClientException {
      throw const FormatException(
        'Upload interrupted. Check your connection and retry.',
      );
    }
    if (response.statusCode == 413) {
      throw const FormatException(
        'Cloudinary rejected the file size. Choose a smaller file.',
      );
    }
    if (response.statusCode != 200) {
      throw const FormatException(
        'Upload failed. Check the file format and unsigned preset.',
      );
    }
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw const FormatException('Cloudinary did not confirm the upload.');
    }
    if (data is! Map) {
      throw const FormatException('Cloudinary did not confirm the upload.');
    }
    final url = data['secure_url'];
    final id = data['public_id'];
    if (url is! String ||
        !url.startsWith(
          'https://res.cloudinary.com/$cloudName/$type/upload/',
        ) ||
        id is! String ||
        id.isEmpty ||
        data['resource_type'] != type ||
        data['type'] != 'upload' ||
        data['bytes'] != file.size ||
        (!picture && !id.toLowerCase().endsWith('.$extension'))) {
      throw const FormatException(
        'Check the upload preset and original file format.',
      );
    }
    return {
      'publicId': id,
      'resourceType': type,
      'type': 'upload',
      'secureUrl': url,
    };
  }

  Map<String, dynamic> orderData(PrintingDraft draft) {
    return {
      'customerUid': draft.customerUid,
      'file': draft.uploadedFile,
      'filename': draft.file.name,
      'format': draft.file.format.toLowerCase(),
      'size': draft.file.size,
      'service': draft.service,
      'quantity': draft.quantity,
      'instructions': draft.instructions.trim(),
      'pickupAt': Timestamp.fromDate(draft.pickupAt),
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'Pending',
      'paymentMethod': draft.paymentMethod,
      'paymentStatus': draft.paymentStatus,
      if (draft.online) ...{
        'paymentProvider': draft.provider,
        'proofUrl': draft.proof.uploadedUrl,
      },
      'rate': draft.rate,
      'totalUnits': draft.totalUnits,
      'total': draft.total,
      if (draft.picture) ...{
        'paperSize': 'Photo Paper',
        'pictureSize': draft.pictureSize,
        'piecesPerSet': draft.piecesPerSet,
        'oneByOne': draft.pictureSize == 'Mixed Package'
            ? 2
            : draft.pictureSize == '1×1 inch'
            ? 8
            : 0,
        'twoByTwo': draft.pictureSize == 'Mixed Package'
            ? 2
            : draft.pictureSize == '2×2 inches'
            ? 4
            : 0,
      } else ...{
        'printingType': draft.printingType,
        'paperSize': draft.paperSize,
        'pageCount': draft.file.pageCount,
      },
    };
  }

  Future<String> submit(PrintingDraft draft) async {
    final session = auth ?? FirebaseAuth.instance;
    final user = session.currentUser;
    if (user == null ||
        !user.emailVerified ||
        user.isAnonymous ||
        (draft.customerUid != null && draft.customerUid != user.uid)) {
      throw const FormatException(
        'Please sign in with your verified customer account.',
      );
    }
    final error =
        draft.preferenceError ??
        draft.paymentError ??
        draft.scheduleError(DateTime.now());
    if (error != null) throw FormatException(error);
    if (draft.instructions.length > 2000) {
      throw const FormatException(
        'Shorten your instructions to 2,000 characters.',
      );
    }
    draft.customerUid = user.uid;
    final orders = (database ?? FirebaseFirestore.instance).collection(
      'orders',
    );
    draft.orderId ??= orders.doc().id;
    //reuse the upload when retrying the same draft
    draft.uploadedFile ??= await upload(draft);
    if (draft.online && session.currentUser?.uid == user.uid) {
      await uploadProof(draft.proof);
    }
    if (session.currentUser?.uid != user.uid) {
      throw const FormatException('The account changed. Please sign in again.');
    }
    final scheduleError = draft.scheduleError(DateTime.now());
    if (scheduleError != null) throw FormatException(scheduleError);
    try {
      await orders.doc(draft.orderId!).set(orderData(draft));
      return draft.orderId!;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw const FormatException(
          'Order write denied. Check My Orders for an existing submission and verify your permissions.',
        );
      }
      throw const FormatException(
        'Could not confirm the order. Check My Orders before retrying.',
      );
    }
  }
}
