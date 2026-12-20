import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'local_print_file.dart';
import 'printing_draft.dart';
import 'order_service.dart';
import 'printing_flow_widgets.dart';
import 'printing_review.dart';
import 'printing_widgets.dart';

class PrintingPreferencesPage extends StatefulWidget {
  const PrintingPreferencesPage({super.key, required this.draft, this.service});
  final OrderService? service;
  final PrintingDraft draft;

  @override
  State<PrintingPreferencesPage> createState() =>
      _PrintingPreferencesPageState();
}

class _PrintingPreferencesPageState extends State<PrintingPreferencesPage> {
  late final TextEditingController instructions;
  bool busy = false;
  PrintingDraft get draft => widget.draft;

  @override
  void initState() {
    super.initState();
    instructions = TextEditingController(text: draft.instructions);
  }

  @override
  void dispose() {
    instructions.dispose();
    super.dispose();
  }

  Future<void> replaceFile() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final file = draft.picture
          ? await pickPrintPhoto()
          : await pickPrintDocument();
      if (!mounted || file == null) return;
      setState(() {
        draft.file = file;
        draft.uploadedFile = null;
        draft.choosePayment(false);
      });
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Unable to read this file. Please choose another file.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> review() async {
    if (busy) return;
    if (draft.preferenceError != null) {
      showMessage(context, draft.preferenceError!);
      return;
    }
    setState(() => busy = true);
    try {
      await draft.checkFile();
      if (!mounted) return;
      final home = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PrintingReviewPage(draft: draft, service: widget.service),
        ),
      );
      if (!mounted) return;
      if (home == true) Navigator.pop(context, true);
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'The selected file is unavailable. Replace it before continuing.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget quantityControls() {
    return printingPanel([
      Row(
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            onPressed: busy || draft.quantity <= 1
                ? null
                : () => setState(() => draft.quantity--),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Expanded(
            child: Text(
              '${draft.quantity}',
              textAlign: TextAlign.center,
              style: customerTextStyle(17, 24, weight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Increase quantity',
            onPressed: busy ? null : () => setState(() => draft.quantity++),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    ]);
  }

  Widget photoLayout() {
    return printingPanel([
      for (int row = 0; row < draft.piecesPerSet ~/ 2; row++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              for (int column = 0; column < 2; column++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: printingPhoto(
                      draft,
                      width: 90,
                      height:
                          draft.pictureSize == '1×1 inch' ||
                              (draft.pictureSize == 'Mixed Package' && row == 0)
                          ? 60
                          : 120,
                    ),
                  ),
                ),
            ],
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return buildPrintingPage(
      context,
      title: draft.service,
      step: 1,
      footer: buildPrintingButton(
        label: busy ? 'Please wait…' : 'Continue to Review',
        onPressed: busy ? null : review,
      ),
      children: [
        printingSection(
          draft.picture ? 'Selected Photo' : 'Selected Document',
          [
            printingPanel([
              printingFileSummary(draft),
              if (draft.file.pageCount != null)
                Text(
                  '${draft.file.pageCount} pages',
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
              printingAction(
                draft.picture ? 'Change Photo' : 'Replace File',
                Icons.swap_horiz,
                busy ? null : replaceFile,
              ),
            ]),
          ],
        ),
        if (!draft.picture) ...[
          printingSection('Printing Type', [
            for (final type in documentRates.keys)
              printingChoice(
                label: type,
                description:
                    '${printingMoney(documentRates[type]![draft.paperSize]!)} per page',
                selected: draft.printingType == type,
                icon: type == 'Colored'
                    ? Icons.palette_outlined
                    : Icons.print_outlined,
                onTap: busy
                    ? null
                    : () => setState(() => draft.printingType = type),
              ),
          ]),
          printingSection('Paper Size', [
            for (final size in paperSizes.keys)
              printingChoice(
                label: size,
                description: paperSizes[size]!,
                selected: draft.paperSize == size,
                icon: Icons.description_outlined,
                onTap: busy
                    ? null
                    : () => setState(() => draft.paperSize = size),
              ),
          ]),
        ] else
          printingSection('Picture Size', [
            for (final size in pictureRates.keys)
              printingChoice(
                label: size,
                description:
                    '${packageContents(size)} · ${printingMoney(pictureRates[size]!)} per set',
                selected: draft.pictureSize == size,
                icon: Icons.person_outline,
                onTap: busy
                    ? null
                    : () => setState(() => draft.pictureSize = size),
              ),
          ]),
        printingSection(draft.picture ? 'Sets' : 'Copies', [
          quantityControls(),
        ]),
        if (draft.picture) printingSection('Layout per set', [photoLayout()]),
        TextField(
          controller: instructions,
          enabled: !busy,
          minLines: 2,
          maxLines: null,
          decoration: printingInput('Special instructions', hint: 'Optional'),
          onChanged: (value) => draft.instructions = value,
        ),
        const SizedBox(height: 24),
        printingSection('Price', [
          printingPanel([printingPrice(draft)]),
        ]),
      ],
    );
  }
}
