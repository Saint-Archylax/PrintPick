import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'history.dart';
import 'orders.dart';
import 'printing_draft.dart';
import 'print_order.dart';
import 'order_service.dart';
import 'select_service.dart';
import 'welcome.dart';

String customerName(User user) {
  final name = user.displayName?.trim() ?? '';
  if (name.isNotEmpty) return name;
  final email = user.email?.trim() ?? '';
  return email.isEmpty ? 'Customer' : email;
}

String customerFirstName(User user) {
  final name = user.displayName?.trim() ?? '';
  return name.isEmpty ? 'Customer' : name.split(' ').first;
}

class CustomerLandingPage extends StatefulWidget {
  const CustomerLandingPage({super.key, required this.user, this.service});
  final OrderService? service;
  final User user;

  @override
  State<CustomerLandingPage> createState() => _CustomerLandingPageState();
}

class _CustomerLandingPageState extends State<CustomerLandingPage> {
  late final OrderService service;
  Stream<List<PrintOrder>>? orders;
  @override
  void initState() {
    super.initState();
    service = widget.service ?? OrderService();
    orders = service.watch(widget.user.uid);
  }

  int selectedPage = 0;
  bool busy = false;

  Future<void> signOut() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      //sign out user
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

  Future<void> showProfileMenu() async {
    if (busy) return;
    //show profile menu
    final selection = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: menuColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderColor),
        ),
        contentPadding: const EdgeInsets.all(12),
        content: SizedBox(
          width: 212,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              buildMenuItem(dialogContext, 'My Profile', Icons.person_outline),
              buildMenuItem(
                dialogContext,
                'Account Settings',
                Icons.settings_outlined,
              ),
              buildMenuItem(
                dialogContext,
                'About PrintPick',
                Icons.info_outline,
              ),
              const Divider(color: borderColor),
              buildMenuItem(
                dialogContext,
                'Logout',
                Icons.logout,
                color: logoutColor,
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selection == null) return;
    if (selection == 'Logout') {
      await signOut();
    } else if (selection == 'About PrintPick') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: menuColor,
          title: const Text('About PrintPick'),
          content: const Text(
            'PrintPick: A Mobile-Based Document Printing and Pickup Management System.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } else {
      showMessage(context, '$selection is currently unavailable.');
    }
  }

  Widget buildMenuItem(
    BuildContext context,
    String label,
    IconData icon, {
    Color color = primaryTextColor,
  }) {
    return TextButton(
      onPressed: () => Navigator.pop(context, label),
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 22,
            color: color == logoutColor ? logoutColor : mutedColor,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: backgroundColor,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SizedBox(
          width: 400,
          child: Column(
            children: [
              Expanded(
                child: StreamBuilder<List<PrintOrder>>(
                  stream: orders,
                  builder: (context, snapshot) {
                    final records = snapshot.data ?? <PrintOrder>[];
                    final message = snapshot.hasError
                        ? 'Unable to load orders.'
                        : !snapshot.hasData
                        ? 'Loading orders…'
                        : null;
                    if (selectedPage == 0) {
                      return buildHome(
                        filterActiveOrders(records, 'All'),
                        message,
                      );
                    }
                    if (message != null) return Center(child: Text(message));
                    if (selectedPage == 1) {
                      return OrdersPage(orders: records, service: service);
                    }
                    return HistoryPage(orders: records, service: service);
                  },
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(),
                ),
              buildNavigation(),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildNavigation() {
    const labels = ['Home', 'Orders', 'History'];
    const icons = [
      Icons.home_outlined,
      Icons.assignment_outlined,
      Icons.history,
    ];
    return Container(
      color: navigationColor,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (int index = 0; index < labels.length; index++)
            Expanded(
              child: TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() => selectedPage = index),
                style: TextButton.styleFrom(
                  foregroundColor: selectedPage == index
                      ? tealColor
                      : mutedColor,
                  minimumSize: const Size(0, 67),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icons[index], size: 24),
                    const SizedBox(height: 4),
                    Text(
                      labels[index],
                      style: customerTextStyle(
                        14,
                        19,
                        color: selectedPage == index ? tealColor : mutedColor,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget buildHome(List<PrintOrder> active, String? message) {
    final media = MediaQuery.of(context);
    final stackPrices =
        media.size.width.clamp(0.0, 400.0) - 72 < media.textScaler.scale(220);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildHomeHeader(),
          const SizedBox(height: 24),
          Text(
            'Welcome back, ${customerFirstName(widget.user)}!',
            style: customerTextStyle(25, 32, weight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Ready to print?',
            style: customerTextStyle(16, 21, weight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose a document or ID photo.',
            style: customerTextStyle(15, 21, color: mutedColor),
          ),
          const SizedBox(height: 24),
          buildStartOrderCard(),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Active Orders',
                  style: customerTextStyle(19, 25, weight: FontWeight.w600),
                ),
              ),
              InkWell(
                onTap: busy ? null : () => setState(() => selectedPage = 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Text(
                        'View all',
                        style: customerTextStyle(
                          14,
                          20,
                          color: accentTextColor,
                          weight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: 18, color: primaryColor),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (message != null || active.isEmpty)
            Text(
              message ?? 'No active orders yet.',
              style: customerTextStyle(15, 22, color: mutedColor),
            )
          else
            OrderCard(
              order: active.first,
              compact: true,
              stackPayment: stackPrices,
            ),
          const SizedBox(height: 24),
          Text(
            'Printing Rates',
            style: customerTextStyle(19, 25, weight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: customerCardDecoration(radius: 16),
            child: stackPrices
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      buildRate('Black & White'),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: borderColor),
                      ),
                      buildRate('Colored'),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: buildRate('Black & White')),
                      const SizedBox(width: 16),
                      Container(width: 1, height: 48, color: borderColor),
                      const SizedBox(width: 16),
                      Expanded(child: buildRate('Colored')),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget buildHomeHeader() {
    final photo = widget.user.photoURL;
    Widget avatar = const CircleAvatar(
      radius: 15,
      backgroundColor: accentSurfaceColor,
      child: Icon(Icons.person, color: primaryColor, size: 24),
    );
    if (photo != null && photo.isNotEmpty) {
      avatar = ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Image.network(
          photo,
          width: 30,
          height: 30,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const CircleAvatar(
            radius: 15,
            child: Icon(Icons.person, size: 24),
          ),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: busy ? null : showProfileMenu,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  avatar,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customerName(widget.user),
                          style: customerTextStyle(
                            16,
                            18,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Student',
                              style: TextStyle(
                                fontSize: 13,
                                letterSpacing: 0.11,
                                color: mutedColor,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(
                              Icons.keyboard_arrow_down,
                              color: mutedColor,
                              size: 18,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Image.asset(
          'assets/images/printpick_logo.png.png',
          width: 80,
          height: 70,
        ),
      ],
    );
  }

  Widget buildRate(String label) {
    final value = 'From ${printingMoney(documentRates[label]!['A4']!)}/page';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: customerTextStyle(
            14,
            19,
            color: mutedColor,
            weight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(value, style: customerTextStyle(16, 22, weight: FontWeight.w600)),
      ],
    );
  }

  Widget buildStartOrderCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: customerCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentSurfaceColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.upload_file_outlined, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Start a Printing Order',
                  style: customerTextStyle(18, 22, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Print your documents and ID pictures conveniently.',
            style: customerTextStyle(15, 21, color: mutedColor),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              color: primaryColor,
            ),
            child: ElevatedButton(
              onPressed: busy
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            SelectServicePage(service: widget.service),
                      ),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Start Printing Order',
                textAlign: TextAlign.center,
                style: customerTextStyle(
                  16,
                  21,
                  color: Colors.white,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
