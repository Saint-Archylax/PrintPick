import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/customer_widgets.dart';

import 'customer_test.dart' show pumpCustomer, navigate;
import 'login_sizing_test.dart' show loginCard;
import 'widget_test.dart' show loadAndroidFonts, openLogin, phoneSize;

double contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
}

void main() {
  setUpAll(loadAndroidFonts);

  test('light palette has readable body, secondary and semantic text', () {
    expect(buildPrintPickTheme().brightness, Brightness.light);
    for (final background in [backgroundColor, panelColor]) {
      for (final foreground in [
        primaryTextColor,
        mutedColor,
        accentTextColor,
        amberColor,
        lightBlueColor,
        logoutColor,
      ]) {
        expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
      }
    }
    expect(contrast(primaryColor, panelColor), greaterThanOrEqualTo(4.5));
    expect(
      contrast(accentTextColor, accentSurfaceColor),
      greaterThanOrEqualTo(4.5),
    );
    expect(contrast(Colors.white, primaryColor), greaterThanOrEqualTo(4.5));
    final overlay = buildPrintPickTheme().appBarTheme.systemOverlayStyle!;
    expect(overlay.statusBarIconBrightness, Brightness.dark);
    expect(overlay.systemNavigationBarIconBrightness, Brightness.dark);
  });

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(393, 873),
    const Size(430, 932),
  ]) {
    testWidgets('login alignment and Google separation at $size', (
      tester,
    ) async {
      phoneSize(tester, size);
      await openLogin(tester);
      final card = tester.getRect(loginCard());
      expect(tester.getTopLeft(find.text('Welcome!')).dx, card.left);
      final google = tester.getRect(find.text('Or continue with'));
      expect(google.top - card.bottom, greaterThanOrEqualTo(80));
      for (final widget in tester.widgetList<Container>(
        find.byType(Container),
      )) {
        final decoration = widget.decoration;
        if (decoration is BoxDecoration) expect(decoration.gradient, isNull);
      }
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('customer sections scroll clear of navigation at $size', (
      tester,
    ) async {
      phoneSize(tester, size);
      await pumpCustomer(tester);
      final student = tester.getRect(find.text('Student'));
      final arrow = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
      expect(arrow.left - student.right, closeTo(8, .1));
      for (final label in ['Orders', 'History']) {
        await navigate(tester, label);
        final list = find.byWidgetPredicate(
          (widget) =>
              widget is ListView && widget.scrollDirection == Axis.vertical,
        );
        await tester.drag(list.first, const Offset(0, -2400));
        await tester.pumpAndSettle();
        final lastCard = tester.getRect(find.byType(OrderCard).last);
        final navigation = tester.getRect(
          find.widgetWithText(TextButton, 'Home'),
        );
        expect(lastCard.bottom, lessThanOrEqualTo(navigation.top));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
