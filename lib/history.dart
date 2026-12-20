import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'print_order.dart';
import 'order_service.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.orders, required this.service});
  final OrderService service;
  final List<PrintOrder> orders;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String search = '';
  bool removing = false;

  Future<void> remove(PrintOrder order) async {
    if (removing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove from History?'),
        content: SingleChildScrollView(
          child: Text(
            'Hide ${order.filename} (${order.label}) from your history? The shop keeps the order and file. This does not free cloud storage.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => removing = true);
    try {
      await widget.service.hideCompleted(order);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Could not remove this order. Check your connection and permissions.',
        );
      }
    } finally {
      if (mounted) setState(() => removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    //search order history
    final orders = searchCompletedOrders(widget.orders, search);
    return ListView(
      children: [
        buildCustomerHeading(
          'Order History',
          'View your completed printing transactions.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            onChanged: (value) => setState(() => search = value),
            style: customerTextStyle(15, 21),
            decoration: InputDecoration(
              hintText: 'Search completed orders',
              hintStyle: customerTextStyle(15, 21, color: mutedColor),
              prefixIcon: const Icon(Icons.search, color: mutedColor, size: 20),
              filled: true,
              fillColor: customerCardColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: borderColor),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildOrderCount('Completed Orders', orders.length),
              if (orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No completed orders match your search.',
                    style: TextStyle(color: mutedColor),
                  ),
                ),
              for (final order in orders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      OrderCard(order: order),
                      TextButton(
                        onPressed: removing ? null : () => remove(order),
                        child: const Text('Remove from History'),
                      ),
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
