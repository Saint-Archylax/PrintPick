import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'payment_proof.dart';
import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'printing_confirmation.dart';
import 'order_service.dart';
import 'printing_draft.dart';
import 'printing_flow_widgets.dart';
import 'printing_widgets.dart';

class PrintingReviewPage extends StatefulWidget {
  const PrintingReviewPage({super.key, required this.draft, this.service});
  final OrderService? service;
  final PrintingDraft draft;

  @override
  State<PrintingReviewPage> createState() => _PrintingReviewPageState();
}

class _PrintingReviewPageState extends State<PrintingReviewPage> {
  bool busy = false;
  bool attempted = false;
  bool demoFile = false;
  PrintingDraft get draft => widget.draft;

  final available = <String>[];

  @override
  void initState() {
    super.initState();
    if (draft.online && draft.paymentAmount != draft.total) {
      draft.choosePayment(false);
    }
    if (draft.total != null) loadCodes();
  }

  Future<void> loadCodes() async {
    for (final bank in paymentCodes.keys) {
      try {
        final bytes = await rootBundle.load(paymentCodes[bank]!);
        if (!mounted) return;
        if (bytes.lengthInBytes > 0) setState(() => available.add(bank));
      } catch (_) {
        if (draft.provider == bank && mounted) {
          setState(() => draft.choosePayment(false));
        }
      }
    }
  }

  Widget option(String label, bool selected, VoidCallback? action) {
    return TextButton(
      onPressed: busy || draft.proof.picking ? null : action,
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(action == null ? '$label · Unavailable' : label),
          ),
        ],
      ),
    );
  }

  Widget payment() {
    final bank = draft.provider;
    return printingSection('Payment Method', [
      printingPanel([
        option(
          'Pay at Shop',
          !draft.online,
          () => setState(() => draft.choosePayment(false)),
        ),
        option(
          'Online Payment',
          draft.online,
          available.isEmpty
              ? null
              : () {
                  if (!draft.online) {
                    setState(
                      () => draft.choosePayment(true, bank: available.first),
                    );
                  }
                },
        ),
        if (draft.total == null)
          const Text('Pay at pickup after the shop confirms the page count.'),
        if (draft.online) ...[
          printingDivider(),
          for (final name in paymentCodes.keys)
            option(
              name,
              bank == name,
              available.contains(name)
                  ? () {
                      if (name != bank) {
                        setState(() => draft.choosePayment(true, bank: name));
                      }
                    }
                  : null,
            ),
          if (bank != null && available.contains(bank)) ...[
            const SizedBox(height: 8),
            if (bank == 'MariBank') printingValue('Recipient', 'Archyl Ymbol'),
            printingValue(
              'Amount to pay',
              printingMoney(draft.total!),
              total: true,
            ),
            Image.asset(
              paymentCodes[bank]!,
              fit: BoxFit.contain,
              semanticLabel: '$bank payment QR',
            ),
            const SizedBox(height: 12),
            Text(
              'Scan the $bank QR or take a screenshot and open it in your payment app. Check the recipient and amount.',
            ),
            const SizedBox(height: 8),
            Text(
              'For classroom testing, do not send money.',
              style: customerTextStyle(14, 20, color: mutedColor),
            ),
            printingDivider(),
            ProofPanel(proof: draft.proof, busy: busy),
          ],
        ],
      ]),
    ]);
  }

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final previous = draft.pickupDate;
    final date = await showDatePicker(
      context: context,
      initialDate: previous == null || previous.isBefore(today)
          ? today
          : previous,
      firstDate: today,
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && date != null) setState(() => draft.pickupDate = date);
  }

  Future<void> chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: draft.pickupTime ?? TimeOfDay.now(),
    );
    if (mounted && time != null) setState(() => draft.pickupTime = time);
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() => attempted = true);
    if (draft.scheduleError(DateTime.now()) != null) return;
    if (draft.preferenceError != null) {
      showMessage(context, draft.preferenceError!);
      return;
    }
    if (draft.online &&
        (!available.contains(draft.provider) || draft.paymentError != null)) {
      showMessage(
        context,
        draft.paymentError ?? 'Choose an available provider.',
      );
      return;
    }
    if (!demoFile) {
      showMessage(context, 'Confirm that you selected a test file.');
      return;
    }
    setState(() => busy = true);
    try {
      await draft.checkFile();
      if (!mounted || draft.scheduleError(DateTime.now()) != null) return;
      final id = await (widget.service ?? OrderService()).submit(draft);
      if (!mounted) return;
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PrintingConfirmationPage(draft: draft, reference: id),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on FileSystemException {
      if (mounted) {
        showMessage(
          context,
          'The file is unavailable. Go back and replace it.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not confirm submission. Check My Orders before retrying.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = draft.pickupDate;
    final error = attempted || (date != null && draft.pickupTime != null)
        ? draft.scheduleError(DateTime.now())
        : null;
    return PopScope(
      canPop: !busy,
      child: buildPrintingPage(
        context,
        title: 'Review Order',
        onBack: busy ? () {} : null,
        step: 2,
        children: [
          printingSection('Order Summary', [
            printingSummary(
              draft,
              edit: busy ? null : () => Navigator.pop(context),
            ),
          ]),
          printingSection('Pickup Schedule', [
            printingPanel([
              printingAction(
                date == null ? 'Choose Pickup Date' : printingDate(date),
                Icons.calendar_today_outlined,
                busy ? null : chooseDate,
              ),
              printingDivider(),
              printingAction(
                draft.pickupTime == null
                    ? 'Choose Pickup Time'
                    : draft.timeLabel,
                Icons.access_time,
                busy ? null : chooseTime,
              ),
              if (error != null)
                Text(
                  error,
                  style: customerTextStyle(14, 20, color: Colors.red),
                ),
            ]),
          ]),
          payment(),
          Row(
            children: [
              Checkbox(
                value: demoFile,
                onChanged: busy
                    ? null
                    : (value) => setState(() => demoFile = value == true),
              ),
              Expanded(
                child: Text(
                  'I confirm this is a test file.',
                  style: customerTextStyle(14, 20),
                ),
              ),
            ],
          ),
          Text(
            'Anyone with the link may access this file.',
            style: customerTextStyle(14, 20, color: mutedColor),
          ),
          const SizedBox(height: 16),
        ],
        footer: buildPrintingButton(
          label: busy ? 'Submitting…' : 'Confirm Order',
          onPressed: busy ? null : submit,
        ),
      ),
    );
  }
}
