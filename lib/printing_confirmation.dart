import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'printing_draft.dart';
import 'print_order.dart';
import 'printing_flow_widgets.dart';
import 'printing_widgets.dart';

class PrintingConfirmationPage extends StatelessWidget {
  const PrintingConfirmationPage({
    super.key,
    required this.draft,
    required this.reference,
  });
  final String reference;
  final PrintingDraft draft;

  @override
  Widget build(BuildContext context) {
    return buildPrintingPage(
      context,
      title: 'Confirmation',
      step: 3,
      children: [
        const Icon(Icons.task_alt, size: 56, color: primaryColor),
        const SizedBox(height: 12),
        Text(
          'Order Submitted',
          textAlign: TextAlign.center,
          style: customerTextStyle(24, 32, weight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Pending · ${draft.paymentStatus}',
          textAlign: TextAlign.center,
          style: customerTextStyle(15, 22, color: mutedColor),
        ),
        const SizedBox(height: 24),
        printingValue('Order reference', orderLabel(reference)),
        printingSection('Pickup Schedule', [
          printingPanel([
            Text(
              '${printingDate(draft.pickupDate!)} · ${draft.timeLabel}',
              style: customerTextStyle(16, 23, weight: FontWeight.w600),
            ),
          ]),
        ]),
        printingSection('Order Summary', [printingSummary(draft)]),
      ],
      footer: buildPrintingButton(
        label: 'Back to Home',
        onPressed: () => Navigator.pop(context, true),
      ),
    );
  }
}
