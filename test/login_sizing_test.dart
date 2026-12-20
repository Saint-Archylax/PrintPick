import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';

import 'widget_test.dart' show loadAndroidFonts, phoneSize, openLogin;

Finder loginCard() => find.byWidgetPredicate(
  (widget) =>
      widget is Container &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == panelColor,
);

void main() {
  setUpAll(loadAndroidFonts);
  for (final width in [320.0, 360.0, 393.0, 430.0]) {
    testWidgets(
      'login form has balanced content-driven sizing at width $width',
      (tester) async {
        phoneSize(tester, Size(width, 873));
        await openLogin(tester);
        final card = tester.widget<Container>(loginCard());
        final rect = tester.getRect(loginCard());
        expect(rect.width, (width > 400 ? 400 : width) - 40);
        expect(rect.center.dx, closeTo(width / 2, 0.1));
        expect(
          card.padding,
          const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        );
        expect(card.constraints?.maxHeight ?? double.infinity, double.infinity);
        final field = tester.getRect(find.byType(TextField).first);
        expect(field.left - rect.left, closeTo(25, 0.1));
        expect(rect.right - field.right, closeTo(25, 0.1));
        final checkbox = tester.getRect(
          find.byIcon(Icons.check_box_outline_blank),
        );
        expect(checkbox.left, closeTo(field.left, 0.1));
        final prompt = tester.getRect(find.text('Don\u2019t have an account?'));
        final link = tester.getRect(find.text('Register here.'));
        if (width >= 360) {
          expect(prompt.center.dy, closeTo(link.center.dy, 0.1));
          expect((prompt.left + link.right) / 2, closeTo(rect.center.dx, 0.1));
        }
        expect(tester.widget<Text>(find.text('Welcome!')).style!.fontSize, 26);
        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .style!
              .fontSize,
          16,
        );
        expect(
          tester.widget<Text>(find.text('Register here.')).style!.fontSize,
          14,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'form height grows naturally for larger system text and keyboard',
    (tester) async {
      phoneSize(tester, const Size(320, 568));
      await openLogin(tester);
      final normalHeight = tester.getSize(loginCard()).height;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.getSize(loginCard()).height, greaterThan(normalHeight));
      await tester.ensureVisible(find.text('Register here.'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
