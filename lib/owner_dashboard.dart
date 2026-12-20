import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'owner_orders.dart';
import 'owner_finance.dart';
import 'print_order.dart';
import 'owner_order_details.dart';
import 'printing_flow_widgets.dart';
import 'welcome.dart';

class OwnerDashboardPage extends StatefulWidget {
  const OwnerDashboardPage({
    super.key,
    required this.user,
    required this.fullName,
    this.service,
  });
  final OwnerOrders? service;
  final User user;
  final String fullName;

  @override
  State<OwnerDashboardPage> createState() => _OwnerDashboardPageState();
}

class _OwnerDashboardPageState extends State<OwnerDashboardPage> {
  bool busy = false;

  Future<void> signOut() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      //sign out
      await AuthService().signOut();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const WelcomePage()),
      );
    } catch (error) {
      if (mounted) showMessage(context, authenticationMessage(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  late final OwnerOrders service;
  late Stream<List<OwnerOrder>> feed;
  int tab = 0;
  String filter = 'All';
  String search = '';

  @override
  void initState() {
    super.initState();
    service = widget.service ?? OwnerOrders(widget.user.uid);
    feed = watchOrders();
  }

  final names = <String, String>{};

  Stream<List<OwnerOrder>> watchOrders() {
    return service.watch().map((jobs) {
      for (final job in jobs) {
        if (!names.containsKey(job.customer)) {
          names[job.customer] = 'Loading name…';
          loadName(job.customer);
        }
      }
      return jobs;
    });
  }

  Future<void> loadName(String uid) async {
    final name = await service.customerName(uid);
    if (mounted) setState(() => names[uid] = name);
  }

  void changeTab(int index, {String status = 'All'}) {
    if (index == tab) return;
    setState(() {
      tab = index;
      filter = status;
      search = '';
    });
  }

  Future<void> profile(String name) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: menuColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderColor),
        ),
        contentPadding: const EdgeInsets.all(12),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: customerTextStyle(16, 22, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Owner',
                      style: customerTextStyle(14, 20, color: mutedColor),
                    ),
                  ],
                ),
              ),
              const Divider(height: 12, color: borderColor),
              for (final label in ['Sales Log', 'Logout'])
                TextButton(
                  onPressed: () => Navigator.pop(dialog, label),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    minimumSize: const Size(48, 48),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        label == 'Logout'
                            ? Icons.logout
                            : Icons.receipt_long_outlined,
                        size: 22,
                        color: label == 'Logout' ? logoutColor : mutedColor,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: customerTextStyle(
                            15,
                            21,
                            color: label == 'Logout'
                                ? logoutColor
                                : primaryTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'Logout') await signOut();
    if (choice == 'Sales Log') changeTab(4);
  }

  Widget statistic(
    String label,
    int count,
    IconData icon,
    Color color,
    String status,
  ) {
    return Expanded(
      child: Container(
        decoration: customerCardDecoration(),
        child: InkWell(
          onTap: () => changeTab(1, status: status),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count',
                  style: customerTextStyle(
                    23,
                    29,
                    color: color,
                    weight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget summary(List<OwnerOrder> jobs) {
    int count(String status) =>
        jobs.where((job) => job.order.status == status).length;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            statistic(
              'Total Orders',
              jobs.length,
              Icons.assignment_outlined,
              primaryTextColor,
              'All',
            ),
            const SizedBox(width: 10),
            statistic(
              'Pending Orders',
              count('Pending'),
              Icons.access_time,
              amberColor,
              'Pending',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            statistic(
              'Printing Orders',
              count('Printing'),
              Icons.print_outlined,
              lightBlueColor,
              'Printing',
            ),
            const SizedBox(width: 10),
            statistic(
              'Ready for Pickup',
              count('Ready for Pickup'),
              Icons.task_alt,
              accentTextColor,
              'Ready for Pickup',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Recent Orders',
                style: customerTextStyle(19, 25, weight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () => changeTab(1),
              child: const Text('View all'),
            ),
          ],
        ),
      ],
    );
  }

  Widget card(OwnerOrder job) {
    final order = job.order;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        decoration: customerCardDecoration(),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OwnerOrderDetails(
                service: service,
                id: order.reference,
                customerUid: job.customer,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (job.picture)
                      const Icon(
                        Icons.person_outline,
                        color: primaryColor,
                        size: 32,
                      )
                    else
                      documentIcon(job.data['format'], size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.filename,
                            style: customerTextStyle(
                              16,
                              22,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            order.service,
                            style: customerTextStyle(14, 20, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(order.label, style: customerTextStyle(14, 20)),
                Text(
                  names[job.customer] ?? 'Name unavailable',
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
                printingDivider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.status,
                        style: customerTextStyle(
                          15,
                          21,
                          weight: FontWeight.w600,
                          color: order.status == 'Pending'
                              ? amberColor
                              : order.status == 'Printing'
                              ? lightBlueColor
                              : accentTextColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.amountLabel,
                        textAlign: TextAlign.end,
                        style: customerTextStyle(
                          16,
                          22,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  order.paymentStatus,
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: mutedColor,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.pickup,
                        style: customerTextStyle(14, 20),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: primaryColor),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget content(List<OwnerOrder> jobs) {
    if (tab >= 3) {
      return OwnerFinance(
        jobs: jobs,
        service: service,
        log: tab == 4,
        openLog: () => changeTab(4),
      );
    }
    final visible = jobs.where((job) {
      final order = job.order;
      if (tab == 2
          ? order.status != 'Picked Up'
          : !activeStatuses.contains(order.status)) {
        return false;
      }
      final text =
          '${order.label} ${order.reference} ${names[job.customer]} ${order.filename}'
              .toLowerCase();
      return (filter == 'All' || order.status == filter) &&
          text.contains(search);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tab == 0)
          summary(jobs)
        else ...[
          TextButton(
            onPressed: () => changeTab(tab == 1 ? 2 : 1),
            child: Text(tab == 1 ? 'History' : 'Back to Orders'),
          ),
          TextField(
            decoration: printingInput(
              'Search orders',
              hint: 'Reference, name or filename',
            ),
            onChanged: (value) =>
                setState(() => search = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 16),
          if (tab == 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final status in ['All', ...activeStatuses])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TextButton(
                        onPressed: () => setState(() => filter = status),
                        style: TextButton.styleFrom(
                          backgroundColor: filter == status
                              ? accentSurfaceColor
                              : panelColor,
                          foregroundColor: filter == status
                              ? accentTextColor
                              : mutedColor,
                          side: BorderSide(
                            color: filter == status
                                ? primaryColor
                                : borderColor,
                          ),
                          minimumSize: const Size(48, 48),
                        ),
                        child: Text(status),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          buildOrderCount(
            tab == 2 ? 'Completed Orders' : 'Active Orders',
            visible.length,
          ),
        ],
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              jobs.isEmpty
                  ? 'No orders yet.'
                  : search.isNotEmpty || filter != 'All'
                  ? 'No matching orders.'
                  : tab == 2
                  ? 'No completed orders yet.'
                  : 'No active orders.',
              style: customerTextStyle(16, 22, color: mutedColor),
            ),
          ),
        for (int i = 0; i < visible.length && (tab != 0 || i < 3); i++)
          card(visible[i]),
      ],
    );
  }

  Widget results(AsyncSnapshot<List<OwnerOrder>> snapshot) {
    if (snapshot.hasError) {
      return printingPanel([
        const Text(
          'Unable to load orders. Check your connection and owner access.',
        ),
        TextButton(
          onPressed: () => setState(() => feed = watchOrders()),
          child: const Text('Retry'),
        ),
      ]);
    }
    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    return content(snapshot.data!);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<OwnerOrder>>(
      stream: feed,
      builder: (context, snapshot) => dashboard(snapshot),
    );
  }

  Widget dashboard(AsyncSnapshot<List<OwnerOrder>> snapshot) {
    final name = widget.fullName.trim().isEmpty
        ? widget.user.displayName ?? 'Shop Owner'
        : widget.fullName;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: busy ? null : () => profile(name),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: accentSurfaceColor,
                        child: Icon(Icons.person_outline, color: primaryColor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: customerTextStyle(
                                16,
                                22,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Owner',
                              style: customerTextStyle(
                                14,
                                20,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down, color: mutedColor),
                    ],
                  ),
                ),
              ),
              Image.asset(
                'assets/images/printpick_logo.png.png',
                width: 68,
                height: 56,
                fit: BoxFit.contain,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tab == 0
                ? 'Owner Dashboard'
                : tab == 1
                ? 'Manage Orders'
                : tab == 2
                ? 'Order History'
                : tab == 3
                ? 'Finance Management'
                : 'Sales Log',
            style: customerTextStyle(25, 32, weight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          results(snapshot),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: backgroundColor,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SizedBox(
          width: 400,
          height: double.infinity,
          child: tab == 1 || tab == 3
              ? ListView(children: [body])
              : SingleChildScrollView(child: body),
        ),
      ),
      bottomNavigationBar: Container(
        color: panelColor,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            for (final index in [0, 1, 3])
              Expanded(
                child: TextButton(
                  onPressed: busy ? null : () => changeTab(index),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    foregroundColor:
                        (tab == index ||
                            (tab == 2 && index == 1) ||
                            (tab == 4 && index == 3))
                        ? accentTextColor
                        : mutedColor,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        [
                          Icons.dashboard_outlined,
                          Icons.assignment_outlined,
                          Icons.history,
                          Icons.account_balance_wallet_outlined,
                        ][index],
                      ),
                      Text(
                        ['Home', 'Orders', 'History', 'Finance'][index],
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
