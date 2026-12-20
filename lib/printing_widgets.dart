import 'package:flutter/material.dart';

import 'auth_widgets.dart';
import 'customer_widgets.dart';

BoxDecoration printingCardDecoration() {
  return BoxDecoration(
    color: panelColor,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: borderColor),
  );
}

Widget buildPrintingPage(
  BuildContext context, {
  required String title,
  required List<Widget> children,
  int? step,
  Widget? footer,
  VoidCallback? onBack,
}) {
  final header = Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
    child: TextButton(
      onPressed: onBack ?? () => Navigator.pop(context),
      style: TextButton.styleFrom(
        foregroundColor: primaryTextColor,
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 44),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 32,
            child: Icon(Icons.chevron_left, size: 21, color: primaryColor),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              title,
              style: customerTextStyle(19, 27, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
  final contentChildren = <Widget>[...children];
  if (footer != null) contentChildren.add(footer);
  final content = Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: contentChildren,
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
        child: step == null
            ? Column(
                children: [
                  header,
                  Expanded(child: SingleChildScrollView(child: content)),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  children: [
                    header,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (int index = 1; index <= 3; index++)
                                Expanded(
                                  child: Container(
                                    height: 3,
                                    margin: EdgeInsets.only(
                                      right: index == 3 ? 0 : 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: index <= step
                                          ? primaryColor
                                          : borderColor,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Step $step of 3 · ${step == 1
                                ? 'Printing Preferences'
                                : step == 2
                                ? 'Review and Scheduling'
                                : 'Confirmation'}',
                            style: customerTextStyle(14, 20, color: mutedColor),
                          ),
                        ],
                      ),
                    ),
                    content,
                  ],
                ),
              ),
      ),
    ),
  );
}

Widget buildPrintingButton({
  required String label,
  required VoidCallback? onPressed,
  bool outlined = false,
  bool compact = false,
}) {
  return Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 48),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(40),
      border: outlined ? Border.all(color: borderColor) : null,
      color: outlined ? panelColor : primaryColor,
    ),
    child: ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        foregroundColor: outlined ? primaryColor : Colors.white,
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: mutedColor,
        shadowColor: Colors.transparent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        minimumSize: Size.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: customerTextStyle(
          compact ? 15 : 17,
          compact ? 20 : 23,
          color: outlined ? primaryColor : Colors.white,
          weight: FontWeight.w600,
        ),
      ),
    ),
  );
}

Widget buildSelectionTitle(String title) {
  return Text(title, style: customerTextStyle(24, 31, weight: FontWeight.bold));
}
