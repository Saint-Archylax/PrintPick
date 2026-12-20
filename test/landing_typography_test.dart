import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test.dart' show pumpCustomer, TestUser;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

void main() {
  setUpAll(loadAndroidFonts);

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 873),
    const Size(400, 840),
  ]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('home at $size and text scale $scale stays readable', (
        tester,
      ) async {
        phoneSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpCustomer(
          tester,
          user: TestUser(displayName: 'A long authenticated customer name'),
        );
        expect(tester.takeException(), isNull);
        final scroll = find.byType(SingleChildScrollView);
        for (final label in [
          'Start Printing Order',
          'Research Paper.docx',
          'Payment due at pickup',
          'From ₱5.00/page',
        ]) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final bounds = tester.getRect(find.text(label));
          final viewport = tester.getRect(scroll);
          expect(bounds.left, greaterThanOrEqualTo(viewport.left));
          expect(bounds.right, lessThanOrEqualTo(viewport.right));
          expect(bounds.overlaps(viewport), isTrue);
        }
        final nav = find.widgetWithText(TextButton, 'Home');
        expect(tester.getSize(nav).height, greaterThanOrEqualTo(48));
        expect(
          tester.getSize(find.text('₱150.00')).height,
          lessThanOrEqualTo(23 * scale + 1),
        );
      });
    }
  }
}
