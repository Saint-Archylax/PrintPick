import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'owner_orders.dart';
import 'owner_order_details.dart';
import 'printing_draft.dart';
import 'printing_flow_widgets.dart';

DateTime manilaTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 8));

DateTime localPayment(OwnerOrder job) =>
    manilaTime((job.data['paidAt'] as Timestamp).toDate());

String monthLabel(int key) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${months[key % 100 - 1]} ${key ~/ 100}';
}

class SalesReport {
  int daily = 0;
  int weekly = 0;
  int monthly = 0;
  int undated = 0;
  final past = <int, int>{};
  final recent = <OwnerOrder>[];

  SalesReport(List<OwnerOrder> jobs, DateTime now) {
    final today = manilaTime(now);
    final midnight = DateTime.utc(today.year, today.month, today.day);
    final monday = midnight.subtract(Duration(days: today.weekday - 1));
    final seen = <String>{};
    for (final job in jobs) {
      final order = job.order;
      final amount = job.data['total'];
      final online =
          order.online &&
          order.paymentStatus == 'Paid Online' &&
          ['Printing', 'Ready for Pickup', 'Picked Up'].contains(order.status);
      final cash =
          order.paymentMethod == 'Pay at Shop' &&
          order.status == 'Picked Up' &&
          order.paymentStatus == 'Paid at Shop';
      if ((!cash && !online) ||
          amount is! int ||
          amount <= 0 ||
          !seen.add(order.reference)) {
        continue;
      }
      if (job.data['paidAt'] is! Timestamp) {
        undated++;
        continue;
      }
      final paid = localPayment(job);
      if (!paid.isBefore(midnight.add(const Duration(days: 1)))) continue;
      if (!paid.isBefore(midnight)) daily += amount;
      if (!paid.isBefore(monday)) weekly += amount;
      if (paid.month == today.month && paid.year == today.year) {
        monthly += amount;
      } else {
        final key = paid.year * 100 + paid.month;
        past[key] = (past[key] ?? 0) + amount;
      }
      recent.add(job);
    }
    recent.sort((a, b) => localPayment(b).compareTo(localPayment(a)));
  }
}

class OwnerFinance extends StatefulWidget {
  const OwnerFinance({
    super.key,
    required this.jobs,
    required this.service,
    required this.log,
    required this.openLog,
  });
  final List<OwnerOrder> jobs;
  final OwnerOrders service;
  final bool log;
  final VoidCallback openLog;
  @override
  State<OwnerFinance> createState() => _OwnerFinanceState();
}

class _OwnerFinanceState extends State<OwnerFinance> {
  Timer? rollover;
  @override
  void initState() {
    super.initState();
    refreshAtMidnight();
  }

  void refreshAtMidnight() {
    final now = manilaTime(DateTime.now());
    final tomorrow = DateTime.utc(now.year, now.month, now.day + 1);
    rollover = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      setState(() {});
      refreshAtMidnight();
    });
  }

  @override
  void dispose() {
    rollover?.cancel();
    super.dispose();
  }

  Widget dashboardCard(String label, IconData icon, int? amount) {
    return Expanded(
      child: Container(
        decoration: customerCardDecoration(),
        child: InkWell(
          onTap: amount == null ? widget.openLog : null,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: accentTextColor),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
                const SizedBox(height: 4),
                if (amount != null)
                  Text(
                    printingMoney(amount),
                    style: customerTextStyle(
                      21,
                      29,
                      color: accentTextColor,
                      weight: FontWeight.bold,
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'View',
                          style: customerTextStyle(
                            17,
                            29,
                            color: accentTextColor,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: primaryColor,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget dashboardRow(Widget left, Widget right) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [left, const SizedBox(width: 10), right],
      ),
    );
  }

  Widget income(String label, int amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: printingPanel([
        Text(label, style: customerTextStyle(16, 22, weight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          printingMoney(amount),
          style: customerTextStyle(
            24,
            30,
            color: accentTextColor,
            weight: FontWeight.bold,
          ),
        ),
      ]),
    );
  }

  Widget transaction(OwnerOrder job) {
    final date = localPayment(job);
    final order = job.order;
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OwnerOrderDetails(
              service: widget.service,
              id: order.reference,
              customerUid: job.customer,
            ),
          ),
        ),
        child: printingPanel([
          Row(
            children: [
              Expanded(
                child: Text(
                  order.label,
                  style: customerTextStyle(16, 22, weight: FontWeight.w600),
                ),
              ),
              const Icon(Icons.chevron_right, color: primaryColor),
            ],
          ),
          Text(
            '${order.provider ?? order.paymentMethod} · ${printingDate(date)} $time',
            style: customerTextStyle(14, 20, color: mutedColor),
          ),
          const SizedBox(height: 4),
          Text(
            order.amountLabel,
            style: customerTextStyle(
              18,
              24,
              weight: FontWeight.bold,
              color: accentTextColor,
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = SalesReport(widget.jobs, DateTime.now());
    final months = report.past.keys.toList()..sort((a, b) => b.compareTo(a));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.log) ...[
          if (months.isEmpty)
            Text(
              'No previous months with recorded sales.',
              style: customerTextStyle(16, 22, color: mutedColor),
            ),
          for (final month in months)
            income(monthLabel(month), report.past[month]!),
        ] else ...[
          dashboardRow(
            dashboardCard('Daily Income', Icons.today_outlined, report.daily),
            dashboardCard(
              'Weekly Income',
              Icons.date_range_outlined,
              report.weekly,
            ),
          ),
          const SizedBox(height: 10),
          dashboardRow(
            dashboardCard(
              'Monthly Income',
              Icons.calendar_month_outlined,
              report.monthly,
            ),
            dashboardCard('Sales Log', Icons.receipt_long_outlined, null),
          ),
          const SizedBox(height: 20),
          printingSection('Recent Payments', [
            if (report.recent.isEmpty) const Text('No dated payments yet.'),
            for (final job in report.recent.take(5)) transaction(job),
          ]),
        ],
      ],
    );
  }
}
