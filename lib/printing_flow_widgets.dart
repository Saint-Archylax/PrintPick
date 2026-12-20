import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'printing_draft.dart';
import 'printing_widgets.dart';

Widget printingSection(String title, List<Widget> children) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: customerTextStyle(19, 25, weight: FontWeight.w600)),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

Widget printingPanel(List<Widget> children) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: printingCardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

Widget printingValue(String label, String value, {bool total = false}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: customerTextStyle(14, 20, color: mutedColor)),
        const SizedBox(height: 4),
        Text(
          value,
          style: customerTextStyle(
            total ? 20 : 16,
            total ? 26 : 23,
            color: total ? accentTextColor : primaryTextColor,
            weight: total ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

Widget printingDivider() => const Padding(
  padding: EdgeInsets.symmetric(vertical: 12),
  child: Divider(height: 1, color: borderColor),
);

Widget printingPhoto(
  PrintingDraft draft, {
  double width = 56,
  double height = 72,
}) {
  return Image.file(
    draft.file.file,
    width: width,
    height: height,
    fit: BoxFit.contain,
    errorBuilder: (context, error, stackTrace) => SizedBox(
      width: width,
      height: height,
      child: const Icon(Icons.broken_image_outlined, color: mutedColor),
    ),
  );
}

Widget printingFileSummary(PrintingDraft draft) {
  return Row(
    children: [
      if (draft.picture)
        printingPhoto(draft)
      else
        documentIcon(draft.file.format),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              draft.file.name,
              style: customerTextStyle(16, 23, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              draft.file.information,
              style: customerTextStyle(13, 19, color: mutedColor),
            ),
          ],
        ),
      ),
      const SizedBox(width: 10),
      const Icon(Icons.task_alt, size: 20, color: primaryColor),
    ],
  );
}

Widget printingChoice({
  required String label,
  required String description,
  required bool selected,
  required VoidCallback? onTap,
  required IconData icon,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      decoration: BoxDecoration(
        color: selected ? accentSurfaceColor : panelColor,
        border: Border.all(color: selected ? primaryColor : borderColor),
        borderRadius: BorderRadius.circular(16),
      ),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: primaryTextColor,
          padding: const EdgeInsets.all(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: primaryColor, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: customerTextStyle(16, 23, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: customerTextStyle(14, 20, color: mutedColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? primaryColor : mutedColor,
              size: 20,
            ),
          ],
        ),
      ),
    ),
  );
}

Widget printingAction(String label, IconData icon, VoidCallback? onPressed) {
  return TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: accentTextColor,
      minimumSize: const Size(0, 48),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

Widget printingPrice(PrintingDraft draft) {
  final amount = draft.total;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (draft.totalUnits != null)
        printingValue(
          draft.picture ? 'Total pictures' : 'Total pages to print',
          '${draft.totalUnits}',
        ),
      printingValue(
        draft.picture ? 'Rate per set' : 'Rate per page',
        printingMoney(draft.rate),
      ),
      if (amount != null)
        printingValue('Total Amount', printingMoney(amount), total: true)
      else
        Text(
          'The shop will confirm the page count and total.',
          style: customerTextStyle(14, 20, color: mutedColor),
        ),
    ],
  );
}

Widget printingSummary(PrintingDraft draft, {VoidCallback? edit}) {
  return printingPanel([
    printingFileSummary(draft),
    if (edit != null) printingAction('Edit', Icons.edit_outlined, edit),
    printingDivider(),
    if (draft.picture) ...[
      printingValue('Picture size', draft.pictureSize!),
      printingValue('Per set', packageContents(draft.pictureSize!)),
      printingValue('Number of sets', '${draft.quantity}'),
      printingValue('Paper type', 'Photo Paper'),
    ] else ...[
      printingValue('Printing type', draft.printingType!),
      printingValue('Paper size', draft.paperSize!),
      if (draft.file.pageCount != null)
        printingValue('Document pages', '${draft.file.pageCount}'),
      printingValue('Number of copies', '${draft.quantity}'),
    ],
    if (draft.instructions.trim().isNotEmpty)
      printingValue('Special instructions', draft.instructions.trim()),
    if (edit == null)
      printingValue('Payment method', draft.provider ?? draft.paymentMethod),
    printingDivider(),
    printingPrice(draft),
  ]);
}

InputDecoration printingInput(String label, {String? hint, String? error}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    errorText: error,
    errorMaxLines: 4,
    labelStyle: customerTextStyle(14, 20, color: mutedColor),
    contentPadding: const EdgeInsets.all(16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: borderColor),
    ),
  );
}
