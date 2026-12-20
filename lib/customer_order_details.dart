import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'print_order.dart';
import 'printing_draft.dart';
import 'printing_flow_widgets.dart';
import 'printing_widgets.dart';

class CustomerOrderDetails extends StatelessWidget {
  const CustomerOrderDetails({super.key, required this.order});
  final PrintOrder order;

  @override
  Widget build(BuildContext context) {
    final data = order.details;
    final photo = order.service == 'ID Picture Printing';
    final created = data['createdAt'];
    final steps = [...activeStatuses, 'Picked Up'];
    final stage = steps.indexOf(order.status);
    return buildPrintingPage(
      context,
      title: 'Order Details',
      children: [
        Text(
          order.label,
          style: customerTextStyle(20, 26, weight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          order.status,
          style: customerTextStyle(
            16,
            22,
            color: stage == 0 ? amberColor : accentTextColor,
            weight: FontWeight.w600,
          ),
        ),
        Text(order.service, style: customerTextStyle(15, 21)),
        if (created is Timestamp)
          Text(
            'Submitted ${created.toDate().toLocal().toString().substring(0, 16)}',
            style: customerTextStyle(14, 20, color: mutedColor),
          ),
        const SizedBox(height: 20),
        printingSection(
          photo ? 'Picture and Printing Details' : 'File and Printing Details',
          [
            printingPanel([
              Text(
                order.filename,
                style: customerTextStyle(16, 22, weight: FontWeight.w600),
              ),
              printingDivider(),
              if (data['format'] is String)
                printingValue('File format', data['format'].toUpperCase()),
              if (photo) ...[
                if (data['pictureSize'] != null)
                  printingValue('Picture size', data['pictureSize']),
                if (data['quantity'] != null)
                  printingValue('Number of sets', '${data['quantity']}'),
                if (data['piecesPerSet'] != null)
                  printingValue('Pieces per set', '${data['piecesPerSet']}'),
              ] else ...[
                if (data['pageCount'] != null || order.price == null)
                  printingValue(
                    'Document pages',
                    data['pageCount']?.toString() ?? 'Awaiting count',
                  ),
                if (data['printingType'] != null)
                  printingValue('Printing type', data['printingType']),
                if (data['quantity'] != null)
                  printingValue('Number of copies', '${data['quantity']}'),
              ],
              if (data['paperSize'] != null)
                printingValue(
                  photo ? 'Paper type' : 'Paper size',
                  data['paperSize'],
                ),
              if (data['totalUnits'] != null)
                printingValue(
                  photo ? 'Total pictures' : 'Total pages to print',
                  '${data['totalUnits']}',
                ),
              if (data['instructions'] is String &&
                  data['instructions'].trim().isNotEmpty)
                printingValue('Special instructions', data['instructions']),
            ]),
          ],
        ),
        printingSection('Order Progress', [
          printingPanel([
            for (int i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      i <= stage
                          ? Icons.check_circle_outline
                          : Icons.radio_button_unchecked,
                      color: i <= stage ? primaryColor : mutedColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        steps[i],
                        style: customerTextStyle(
                          15,
                          21,
                          weight: i == stage
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ]),
        printingSection('Pickup Schedule', [
          printingPanel([Text(order.pickup)]),
        ]),
        printingSection('Payment Information', [
          printingPanel([
            printingValue(
              'Payment method',
              order.provider ?? order.paymentMethod,
            ),
            printingValue('Payment status', order.paymentStatus),
            if (order.rate != null)
              printingValue(
                photo ? 'Rate per set' : 'Rate per page',
                printingMoney(order.rate!),
              ),
            printingValue(
              order.fullyPaid ? 'Amount paid' : 'Total amount',
              order.price == null ? 'Awaiting page count' : order.amountLabel,
              total: true,
            ),
            if (order.requiresProof)
              const Text(
                'Return to My Orders to send a replacement screenshot.',
              ),
          ]),
        ]),
      ],
    );
  }
}
