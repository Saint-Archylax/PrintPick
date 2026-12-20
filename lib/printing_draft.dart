import 'package:flutter/material.dart';

import 'local_print_file.dart';

const documentRates = {
  'Black & White': {'Short': 3, 'A4': 3, 'Long': 4},
  'Colored': {'Short': 5, 'A4': 5, 'Long': 6},
};
const paperSizes = {
  'Short': '8.5 × 11 inches',
  'Long': '8.5 × 13 inches',
  'A4': '210 × 297 mm',
};
const pictureRates = {'1×1 inch': 30, '2×2 inches': 40, 'Mixed Package': 50};
const picturePieces = {'1×1 inch': 8, '2×2 inches': 4, 'Mixed Package': 4};

String packageContents(String size) => size == 'Mixed Package'
    ? 'Two 1×1 and two 2×2 photos'
    : '${picturePieces[size]} photos';

String printingMoney(int value) => '₱${value.toStringAsFixed(2)}';

String printingDate(DateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

const paymentCodes = {
  'MariBank': 'assets/payment/maribank.jpeg',
  'GCash': 'assets/payment/gcash.jpeg',
};

class PaymentProof {
  LocalPrintFile? photo;
  String? uploadedUrl;
  bool confirmed = false;
  bool picking = false;

  void select(LocalPrintFile? file) {
    photo = file;
    uploadedUrl = null;
    confirmed = false;
  }

  bool get ready => !picking && confirmed && photo != null;
}

class PrintingDraft {
  PrintingDraft({required this.file, required this.picture}) {
    printingType = picture ? null : 'Black & White';
    paperSize = picture ? null : 'A4';
    pictureSize = picture ? '2×2 inches' : null;
  }

  LocalPrintFile file;
  final bool picture;
  String? printingType;
  String? paperSize;
  String? pictureSize;
  int quantity = 1;
  String? orderId;
  String? customerUid;
  Map<String, String>? uploadedFile;
  String instructions = '';
  DateTime? pickupDate;
  TimeOfDay? pickupTime;

  String get service => picture ? 'ID Picture Printing' : 'Document Printing';
  bool online = false;
  String? provider;
  int? paymentAmount;
  final proof = PaymentProof();

  String get paymentMethod => online ? 'Online Payment' : 'Pay at Shop';
  String get paymentStatus =>
      online ? 'Awaiting Verification' : 'Payment due at pickup';

  void choosePayment(bool useOnline, {String? bank}) {
    online = useOnline && total != null;
    provider = online ? bank : null;
    paymentAmount = online ? total : null;
    proof.select(null);
  }

  String? get paymentError {
    if (!online) return null;
    if (total == null || paymentAmount != total) {
      return 'Review the new total before paying.';
    }
    if (!paymentCodes.containsKey(provider)) {
      return 'Choose a payment provider.';
    }
    if (!proof.ready) {
      return 'Select and confirm a fictional payment screenshot.';
    }
    return null;
  }

  int get piecesPerSet => picturePieces[pictureSize] ?? 0;
  int get rate => picture
      ? pictureRates[pictureSize] ?? 0
      : documentRates[printingType]?[paperSize] ?? 0;

  int? get totalUnits {
    final units = picture ? piecesPerSet : file.pageCount;
    if (units == null || units < 1 || quantity < 1) return null;
    final result = units * quantity;
    return result > 0 && result ~/ quantity == units ? result : null;
  }

  int? get total {
    final units = picture ? quantity : totalUnits;
    if (units == null || units < 1 || rate < 1) return null;
    final amount = units * rate;
    return amount > 0 && amount ~/ rate == units ? amount : null;
  }

  String? get preferenceError {
    final formats = picture ? ['JPG', 'JPEG', 'PNG'] : ['PDF', 'DOC', 'DOCX'];
    if (!formats.contains(file.format) || file.size < 1) {
      return 'Choose a readable, non-empty supported file.';
    }
    if (quantity < 1) return 'Quantity must be at least 1.';
    if (picture) {
      if (!pictureRates.containsKey(pictureSize)) {
        return 'Select a picture size.';
      }
    } else {
      if (!documentRates.containsKey(printingType)) {
        return 'Select a printing type.';
      }
      if (!paperSizes.containsKey(paperSize)) return 'Select a paper size.';
    }
    if ((picture || file.pageCount != null) &&
        (totalUnits == null || total == null)) {
      return 'Choose a smaller quantity.';
    }
    return null;
  }

  String get timeLabel {
    final time = pickupTime!;
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  DateTime get pickupAt {
    final date = pickupDate!;
    final time = pickupTime!;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String? scheduleError(DateTime now) {
    final date = pickupDate;
    final time = pickupTime;
    if (date == null) return 'Choose a pickup date.';
    if (time == null) return 'Choose a pickup time.';
    if (time.hour < 0 ||
        time.hour > 23 ||
        time.minute < 0 ||
        time.minute > 59) {
      return 'Choose a valid time.';
    }
    if (!pickupAt.isAfter(now)) return 'Choose a future pickup date and time.';
    return null;
  }

  Future<void> checkFile() async {
    final actual = await readPrintFile(
      file.file.path,
      file.name,
      picture ? ['jpg', 'jpeg', 'png'] : ['pdf', 'doc', 'docx'],
    );
    if (actual.size != file.size || actual.size < 1) {
      throw const FormatException(
        'The selected file changed. Replace it and review your order.',
      );
    }
  }
}
