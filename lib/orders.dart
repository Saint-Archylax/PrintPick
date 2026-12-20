import 'package:flutter/material.dart';

import 'order_service.dart';
import 'payment_proof.dart';
import 'printing_draft.dart';
import 'printing_flow_widgets.dart';
import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'print_order.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.orders, this.service});
  final OrderService? service;
  final List<PrintOrder> orders;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final proofs = <String, PaymentProof>{};
  String selectedStatus = 'All';

  @override
  Widget build(BuildContext context) {
    //filter orders
    final orders = filterActiveOrders(widget.orders, selectedStatus);
    for (final order in orders) {
      if (order.requiresProof) proofs[order.reference] ??= PaymentProof();
    }
    return ListView(
      children: [
        buildCustomerHeading(
          'My Orders',
          'Track and manage your printing requests.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final status in [
                  'All',
                  'Pending',
                  'Printing',
                  'Ready for Pickup',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextButton(
                      onPressed: () => setState(() => selectedStatus = status),
                      style: TextButton.styleFrom(
                        backgroundColor: selectedStatus == status
                            ? accentSurfaceColor
                            : customerCardColor,
                        foregroundColor: selectedStatus == status
                            ? accentTextColor
                            : mutedColor,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        side: BorderSide(
                          color: selectedStatus == status
                              ? tealColor
                              : borderColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(40),
                        ),
                      ),
                      child: Text(
                        status,
                        style: customerTextStyle(
                          13,
                          19,
                          color: selectedStatus == status
                              ? accentTextColor
                              : mutedColor,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildOrderCount('Active Orders', orders.length),
              if (orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No active orders match this filter.',
                    style: TextStyle(color: mutedColor),
                  ),
                ),
              for (final order in orders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      OrderCard(order: order),
                      if (order.requiresProof) ...[
                        const SizedBox(height: 8),
                        printingPanel([
                          Text('New proof requested · ${order.provider}'),
                          const SizedBox(height: 8),
                          ProofPanel(
                            proof: proofs[order.reference]!,
                            busy: false,
                            order: order,
                            service: widget.service ?? OrderService(),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
