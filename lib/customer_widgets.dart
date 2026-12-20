import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'print_order.dart';
import 'customer_order_details.dart';

const customerCardColor = panelColor;
const navigationColor = panelColor;
const menuColor = panelColor;
const tealColor = primaryColor;
const amberColor = Color(0xFF946200);
const lightBlueColor = Color(0xFF2463A6);
const logoutColor = Color(0xFFB42332);
const referenceColor = mutedColor;

TextStyle customerTextStyle(
  double size,
  double lineHeight, {
  Color color = primaryTextColor,
  FontWeight weight = FontWeight.normal,
}) {
  return TextStyle(
    fontSize: size,
    height: lineHeight / size,
    letterSpacing: 0,
    fontWeight: weight,
    color: color,
  );
}

BoxDecoration customerCardDecoration({double radius = 20}) {
  return BoxDecoration(
    color: customerCardColor,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor),
  );
}

Widget buildCustomerHeading(String title, String description) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: customerTextStyle(25, 32, weight: FontWeight.bold),
              ),
            ),
            Image.asset(
              'assets/images/printpick_logo.png.png',
              width: 76,
              height: 56,
              fit: BoxFit.contain,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(description, style: customerTextStyle(15, 21, color: mutedColor)),
      ],
    ),
  );
}

Widget buildOrderCount(String title, int count) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: customerTextStyle(19, 25, weight: FontWeight.w600),
          ),
        ),
        Text(
          '$count ${count == 1 ? 'order' : 'orders'}',
          style: customerTextStyle(16, 21),
        ),
      ],
    ),
  );
}

Widget documentIcon(String format, {double size = 40}) => Image.asset(
  format.toUpperCase() == 'PDF'
      ? 'assets/images/file-pdf.png'
      : 'assets/images/file-word.png',
  width: size,
  height: size,
  fit: BoxFit.contain,
);

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    this.compact = false,
    this.stackPayment = false,
  });
  final PrintOrder order;
  final bool compact;
  final bool stackPayment;

  Color get statusColor {
    if (order.status == 'Pending') return amberColor;
    if (order.status == 'Printing') return lightBlueColor;
    return tealColor;
  }

  @override
  Widget build(BuildContext context) {
    final paid = order.fullyPaid;
    final completed = order.status == 'Picked Up';
    return Container(
      decoration: customerCardDecoration(),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CustomerOrderDetails(order: order),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (order.service == 'ID Picture Printing')
                    const Icon(
                      Icons.person_outline,
                      size: 30,
                      color: mutedColor,
                    )
                  else
                    documentIcon(order.filename.split('.').last, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.filename,
                          style: customerTextStyle(
                            16,
                            21,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.label,
                          style: customerTextStyle(
                            13,
                            17,
                            color: referenceColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (compact)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4DC),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        order.status,
                        style: customerTextStyle(
                          14,
                          19,
                          color: statusColor,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: completed ? 1 : 3,
                      child: Text(
                        'Order status',
                        style: customerTextStyle(14, 21, color: mutedColor),
                      ),
                    ),
                    if (completed)
                      const Icon(Icons.task_alt, size: 16, color: tealColor),
                    if (completed) const SizedBox(width: 3),
                    if (completed)
                      Text(
                        order.status,
                        style: customerTextStyle(
                          14,
                          19,
                          color: statusColor,
                          weight: FontWeight.w500,
                        ),
                      )
                    else
                      Expanded(
                        flex: 4,
                        child: Text(
                          order.status,
                          textAlign: TextAlign.right,
                          style: customerTextStyle(
                            14,
                            19,
                            color: statusColor,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: const Divider(height: 1, color: borderColor),
              ),
              if (compact && stackPayment)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Icon(
                            order.paymentMethod == 'Pay at Shop'
                                ? Icons.payments_outlined
                                : order.paymentMethod.startsWith('QR')
                                ? Icons.qr_code
                                : Icons.phone_android,
                            size: 16,
                            color: mutedColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              //shorten the display label only
                              Text(
                                order.provider ??
                                    order.paymentMethod.split(' · ').first,
                                style: customerTextStyle(
                                  14,
                                  19,
                                  weight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (paid)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 3),
                                      child: Icon(
                                        Icons.task_alt,
                                        size: compact ? 11 : 14,
                                        color: tealColor,
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      order.paymentStatus,
                                      style: customerTextStyle(
                                        13,
                                        17,
                                        color: paid ? tealColor : amberColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          completed
                              ? 'Amount paid'
                              : paid
                              ? 'Total'
                              : order.price == null
                              ? 'Awaiting count'
                              : 'Estimated total',
                          textAlign: TextAlign.right,
                          style: customerTextStyle(13, 17, color: mutedColor),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.amountLabel,
                          textAlign: TextAlign.right,
                          style: customerTextStyle(
                            19,
                            23,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Icon(
                        order.paymentMethod == 'Pay at Shop'
                            ? Icons.payments_outlined
                            : order.paymentMethod.startsWith('QR')
                            ? Icons.qr_code
                            : Icons.phone_android,
                        size: 16,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          //shorten the display label only
                          Text(
                            order.provider ??
                                order.paymentMethod.split(' · ').first,
                            style: customerTextStyle(
                              14,
                              19,
                              weight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (paid)
                                Padding(
                                  padding: const EdgeInsets.only(right: 3),
                                  child: Icon(
                                    Icons.task_alt,
                                    size: compact ? 11 : 14,
                                    color: tealColor,
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  order.paymentStatus,
                                  style: customerTextStyle(
                                    13,
                                    17,
                                    color: paid ? tealColor : amberColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            completed
                                ? 'Amount paid'
                                : paid
                                ? 'Total'
                                : order.price == null
                                ? 'Awaiting count'
                                : 'Estimated total',
                            textAlign: TextAlign.right,
                            style: customerTextStyle(13, 17, color: mutedColor),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            order.amountLabel,
                            textAlign: TextAlign.right,
                            style: customerTextStyle(
                              19,
                              23,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: mutedColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      order.pickup,
                      style: customerTextStyle(14, 21, color: mutedColor),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: primaryColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
