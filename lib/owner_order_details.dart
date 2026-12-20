import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'owner_orders.dart';
import 'printing_draft.dart';
import 'printing_flow_widgets.dart';
import 'printing_widgets.dart';

class OwnerOrderDetails extends StatefulWidget {
  const OwnerOrderDetails({
    super.key,
    required this.service,
    required this.id,
    required this.customerUid,
  });
  final OwnerOrders service;
  final String id;
  final String customerUid;

  @override
  State<OwnerOrderDetails> createState() => _OwnerOrderDetailsState();
}

class _OwnerOrderDetailsState extends State<OwnerOrderDetails> {
  late Stream<OwnerOrder?> feed;
  String customer = 'Loading name…';
  String pages = '';
  bool busy = false;
  bool opening = false;

  @override
  void initState() {
    super.initState();
    feed = widget.service.watchOrder(widget.id);
    loadCustomer();
  }

  Future<void> loadCustomer() async {
    final name = await widget.service.customerName(widget.customerUid);
    if (mounted) setState(() => customer = name);
  }

  Future<void> openFile(String url, String format) async {
    if (opening || busy) return;
    setState(() => opening = true);
    const channel = MethodChannel('com.archyl.printpick/files');
    try {
      await channel.invokeMethod<void>('open', {'url': url, 'format': format});
    } on PlatformException catch (error) {
      if (!mounted) return;
      showMessage(
        context,
        error.code == 'delivery-denied'
            ? 'File access denied. Check Cloudinary delivery settings.'
            : error.code == 'no-viewer'
            ? 'Install a compatible document viewer to open this file.'
            : 'Cannot open the file. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> save(
    OwnerOrder job, {
    bool count = false,
    bool request = false,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (request) {
        await widget.service.requestProof(job);
        return;
      }
      final verify = job.awaiting;
      if (!count && (verify || job.order.status == 'Ready for Pickup')) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(verify ? 'Confirm payment' : 'Confirm pickup'),
            content: Text(
              verify
                  ? 'Have you confirmed ${job.order.amountLabel} in your ${job.order.provider} account?'
                  : job.order.online
                  ? 'Already paid online. Have you handed over the order?'
                  : 'Have you received ${job.order.amountLabel} and handed over this order?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  verify
                      ? 'Verify and start printing'
                      : job.order.online
                      ? 'Confirm pickup'
                      : 'Confirm payment and pickup',
                ),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      await widget.service.update(job, pages: count ? pages : null);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Update failed. Check the order status, owner access and connection.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: customerTextStyle(14, 20, color: mutedColor),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: customerTextStyle(15, 21, weight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget section(String title, List<Widget> fields) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: printingPanel([
        Text(title, style: customerTextStyle(17, 23, weight: FontWeight.w600)),
        printingDivider(),
        ...fields,
      ]),
    );
  }

  List<Widget> details(OwnerOrder job) {
    final order = job.order;
    final d = job.data;
    final url = job.fileUrl;
    final count = job.pageUpdate(pages);
    final next = job.nextUpdate;
    return [
      Text(
        order.label,
        style: customerTextStyle(19, 26, weight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      Text(
        order.status,
        style: customerTextStyle(
          16,
          22,
          color: order.status == 'Pending' ? amberColor : accentTextColor,
          weight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 16),
      section('Customer information', [
        printingValue('Customer', customer),
        printingValue('Pickup schedule', order.pickup),
      ]),
      section(order.service, [
        Row(
          children: [
            if (job.picture && url != null)
              Image.network(
                url,
                width: 60,
                height: 76,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) =>
                    const Icon(Icons.broken_image_outlined),
              )
            else if (!job.picture)
              documentIcon(d['format']),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                order.filename,
                style: customerTextStyle(16, 22, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (url == null)
          const Text('File link unavailable.')
        else
          buildPrintingButton(
            label: opening
                ? 'Opening…'
                : job.picture
                ? 'Open Photo'
                : 'Open Document',
            outlined: true,
            onPressed: busy || opening
                ? null
                : () => openFile(url, d['format']),
          ),
      ]),
      section('Printing preferences', [
        if (job.picture) ...[
          field('Package', d['pictureSize']),
          if (d['oneByOne'] > 0) field('1×1 per set', '${d['oneByOne']}'),
          if (d['twoByTwo'] > 0) field('2×2 per set', '${d['twoByTwo']}'),
          field('Sets', '${job.quantity}'),
          field('Total photos', '${d['totalUnits']}'),
          field('Paper', d['paperSize']),
        ] else ...[
          field('Printing type', d['printingType']),
          field('Paper size', d['paperSize']),
          field(
            'Pages per document',
            d['pageCount']?.toString() ?? 'Awaiting count',
          ),
          field('Complete copies', '${job.quantity}'),
          if (d['totalUnits'] != null)
            field('Total pages', '${d['totalUnits']}'),
        ],
        field(
          job.picture ? 'Rate per set' : 'Rate per page',
          printingMoney(order.rate!),
        ),
        if (d['instructions'] != '')
          printingValue('Special instructions', d['instructions']),
      ]),
      if (job.needsCount)
        section('Confirm page count', [
          TextField(
            enabled: !busy,
            keyboardType: TextInputType.number,
            decoration: printingInput(
              'Pages in one document',
              error: pages.isNotEmpty && count == null
                  ? 'Enter a positive whole number.'
                  : null,
            ),
            onChanged: (value) => setState(() => pages = value),
          ),
          const SizedBox(height: 12),
          if (count != null) ...[
            printingValue(
              'Total pages',
              '${count['pageCount']} × ${job.quantity} = ${count['totalUnits']}',
            ),
            printingValue(
              'Calculated total',
              printingMoney(count['total']),
              total: true,
            ),
          ],
          buildPrintingButton(
            label: 'Save Page Count',
            onPressed: opening || busy || count == null
                ? null
                : () => save(job, count: true),
          ),
        ]),
      section(order.online ? 'Online Payment' : 'Payment details', [
        field(
          order.online ? 'Provider' : 'Method',
          order.provider ?? order.paymentMethod,
        ),
        field('Payment status', order.paymentStatus),
        printingDivider(),
        printingValue(
          'Total amount',
          order.price == null ? 'Awaiting page count' : order.amountLabel,
          total: true,
        ),
        if (order.online) ...[
          if (job.proofUrl != null)
            Image.network(
              job.proofUrl!,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) =>
                  const Text('Screenshot unavailable.'),
            )
          else
            const Text('Screenshot unavailable.'),
          if (job.awaiting) ...[
            const SizedBox(height: 12),
            const Text('Check whether the payment arrived in your account.'),
          ],
          if (order.requiresProof)
            const Text('Waiting for a replacement screenshot.'),
        ],
      ]),
      if (next != null)
        buildPrintingButton(
          label: busy
              ? 'Saving…'
              : order.status == 'Pending'
              ? job.awaiting
                    ? 'Verify Payment & Start Printing'
                    : 'Start Printing'
              : order.status == 'Printing'
              ? 'Mark Ready for Pickup'
              : 'Mark Picked Up',
          onPressed: opening || busy ? null : () => save(job),
        ),
      if (job.awaiting) ...[
        const SizedBox(height: 12),
        buildPrintingButton(
          label: 'Request New Proof',
          outlined: true,
          onPressed: opening || busy ? null : () => save(job, request: true),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<OwnerOrder?>(
      stream: feed,
      builder: (context, snapshot) {
        return buildPrintingPage(
          context,
          title: 'Order Details',
          children: [
            if (snapshot.hasError) ...[
              const Text('Unable to load this order.'),
              TextButton(
                onPressed: () =>
                    setState(() => feed = widget.service.watchOrder(widget.id)),
                child: const Text('Retry'),
              ),
            ] else if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (!snapshot.hasData)
              const Text('Order unavailable.')
            else
              ...details(snapshot.data!),
          ],
        );
      },
    );
  }
}
