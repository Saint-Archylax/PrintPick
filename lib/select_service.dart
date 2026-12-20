import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';
import 'local_print_file.dart';
import 'printing_draft.dart';
import 'order_service.dart';
import 'printing_preferences.dart';
import 'printing_widgets.dart';

class SelectServicePage extends StatefulWidget {
  const SelectServicePage({super.key, this.service});
  final OrderService? service;

  @override
  State<SelectServicePage> createState() => _SelectServicePageState();
}

class _SelectServicePageState extends State<SelectServicePage> {
  LocalPrintFile? selectedDocument;
  LocalPrintFile? selectedPhoto;
  bool busy = false;

  Future<void> selectDocument() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final file = await pickPrintDocument();
      if (file == null) return;
      if (!mounted) return;
      setState(() => selectedDocument = file);
      final draft = PrintingDraft(file: file, picture: false);
      final home = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PrintingPreferencesPage(draft: draft, service: widget.service),
        ),
      );
      if (mounted) setState(() => selectedDocument = draft.file);
      if (mounted && home == true) Navigator.pop(context);
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Unable to read this document. Please try another file.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> selectPhoto() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final file = await pickPrintPhoto();
      if (file == null) return;
      if (!mounted) return;
      setState(() => selectedPhoto = file);
      final draft = PrintingDraft(file: file, picture: true);
      final home = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PrintingPreferencesPage(draft: draft, service: widget.service),
        ),
      );
      if (mounted) setState(() => selectedPhoto = draft.file);
      if (mounted && home == true) Navigator.pop(context);
    } on FormatException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Unable to read this picture. Please try another image.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget buildServiceCard(BuildContext context, {required bool picture}) {
    const color = primaryColor;
    final file = picture ? selectedPhoto : selectedDocument;
    final VoidCallback? onSelect = busy
        ? null
        : picture
        ? selectPhoto
        : selectDocument;
    return Container(
      decoration: printingCardDecoration(),
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46.75,
                    height: 51,
                    decoration: BoxDecoration(
                      color: accentSurfaceColor,
                      borderRadius: BorderRadius.circular(12.75),
                    ),
                    child: file != null
                        ? (picture
                              ? Image.file(
                                  file.file,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.broken_image_outlined,
                                        color: mutedColor,
                                      ),
                                )
                              : documentIcon(file.format))
                        : Icon(
                            picture
                                ? Icons.person_outline
                                : Icons.description_outlined,
                            size: 27.625,
                            color: color,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          picture ? 'ID Picture Printing' : 'Document Printing',
                          style: customerTextStyle(
                            19,
                            25,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          picture ? 'JPG, JPEG, and PNG' : 'PDF, DOC, and DOCX',
                          style: customerTextStyle(15, 21, color: mutedColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.chevron_right, size: 21, color: color),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, thickness: 1, color: borderColor),
              const SizedBox(height: 12),
              buildPrintingButton(
                label: picture ? 'Choose Photo' : 'Choose Document',
                compact: true,
                onPressed: onSelect,
              ),
              const SizedBox(height: 12),
              Text(
                picture ? '1×1, 2×2, or mixed' : 'Black & White or Colored',
                style: customerTextStyle(
                  14,
                  20,
                  color: color,
                  weight: FontWeight.w500,
                ),
              ),
              if (file != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Selected: ${file.name}',
                  style: customerTextStyle(14, 20),
                ),
                const SizedBox(height: 4),
                Text(
                  file.information,
                  style: customerTextStyle(14, 20, color: mutedColor),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return buildPrintingPage(
      context,
      title: 'New Printing Order',
      children: [
        buildSelectionTitle('What would you like to\nprint?'),
        const SizedBox(height: 24),
        buildServiceCard(context, picture: false),
        const SizedBox(height: 24),
        buildServiceCard(context, picture: true),
      ],
    );
  }
}
