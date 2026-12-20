import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'local_print_file.dart';
import 'order_service.dart';
import 'print_order.dart';
import 'printing_draft.dart';
import 'printing_widgets.dart';

class ProofPanel extends StatefulWidget {
  const ProofPanel({
    super.key,
    required this.proof,
    required this.busy,
    this.order,
    this.service,
  });
  final PaymentProof proof;
  final bool busy;
  final PrintOrder? order;
  final OrderService? service;

  @override
  State<ProofPanel> createState() => _ProofPanelState();
}

class _ProofPanelState extends State<ProofPanel> {
  bool sending = false;
  PaymentProof get proof => widget.proof;

  Future<void> choose() async {
    final current = proof;
    if (current.picking || sending || widget.busy) return;
    setState(() => current.picking = true);
    try {
      final picked = await pickPrintPhoto();
      if (picked == null || !mounted || current != proof) return;
      if (picked.size < 1 || picked.size > 10 * 1024 * 1024) {
        throw const FormatException('Choose a screenshot up to 10 MiB.');
      }
      current.select(picked);
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Unable to read this screenshot.');
    } finally {
      current.picking = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> send() async {
    if (!proof.ready || sending) return;
    final sent = proof;
    setState(() => sending = true);
    try {
      await widget.service!.replaceProof(widget.order!, proof);
      sent.select(null);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not send proof. Check the order and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.busy || proof.picking || sending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Use a fictional receipt only. Anyone with the link can view it. Never upload a real payment screenshot.',
          style: customerTextStyle(14, 20),
        ),
        const SizedBox(height: 12),
        if (proof.photo != null) ...[
          Image.file(
            proof.photo!.file,
            height: 240,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) =>
                const Text('Preview unavailable. Choose another screenshot.'),
          ),
          const SizedBox(height: 12),
        ],
        buildPrintingButton(
          label: proof.photo == null
              ? 'Choose Screenshot'
              : 'Replace Screenshot',
          outlined: true,
          onPressed: locked ? null : choose,
        ),
        if (proof.photo != null)
          Row(
            children: [
              Checkbox(
                value: proof.confirmed,
                onChanged: locked
                    ? null
                    : (value) =>
                          setState(() => proof.confirmed = value == true),
              ),
              const Expanded(
                child: Text('I confirm this receipt is fictional.'),
              ),
            ],
          ),
        if (widget.order != null) ...[
          const SizedBox(height: 12),
          buildPrintingButton(
            label: sending ? 'Sending…' : 'Send New Proof',
            onPressed: locked || !proof.ready ? null : send,
          ),
        ],
      ],
    );
  }
}
