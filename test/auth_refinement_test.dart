import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/main.dart';

import 'widget_test.dart' show loadAndroidFonts, phoneSize, openLogin;

Finder sloganPhrase(String word) =>
    find.ancestor(of: find.text(word), matching: find.byType(Wrap)).first;

void expectRegistrationCentered(WidgetTester tester, double center) {
  final prompt = tester.getRect(find.text('Don\u2019t have an account?'));
  final link = tester.getRect(find.text('Register here.'));
  expect((prompt.left + link.right) / 2, closeTo(center, 0.5));
  expect(prompt.center.dy, closeTo(link.center.dy, 0.5));
}

void main() {
  setUpAll(loadAndroidFonts);

  testWidgets(
    'welcome keeps logo and centers the slogan with an eight pixel gap',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await tester.pumpWidget(const MyApp());
      final upload = tester.getRect(sloganPhrase('Upload'));
      final print = tester.getRect(sloganPhrase('Print'));
      final pick = tester.getRect(sloganPhrase('Pick up'));
      expect(print.left - upload.right, closeTo(8, 0.1));
      expect(upload.top, closeTo(print.top, 0.1));
      expect((upload.left + print.right) / 2, closeTo(180, 0.1));
      expect(pick.center.dx, closeTo(180, 0.1));
      expect(pick.top - upload.bottom, closeTo(6, 0.1));
      final logo = tester.getRect(find.byType(Image).first);
      expect(logo, const Rect.fromLTWH(67.5, 69, 225, 217));
      final button = tester.getRect(
        find.widgetWithText(ElevatedButton, 'Login'),
      );
      expect(button.center.dx, closeTo(180, 0.1));
      expectRegistrationCentered(tester, button.center.dx);
      expect(tester.widget<Text>(find.text('Upload')).style!.fontSize, 18);
      expect(tester.widget<Text>(find.text(' your file.')).style!.fontSize, 16);
      expect(tester.widget<Text>(find.text(' with ease.')).style!.fontSize, 16);
      expect(tester.widget<Text>(find.text(' anytime.')).style!.fontSize, 16);
      for (final label in ['Login', 'Continue with Google']) {
        expect(tester.widget<Text>(find.text(label)).style!.fontSize, 16);
      }
      for (final label in [
        'Don\u2019t have an account?',
        'Register here.',
        'Or continue with',
      ]) {
        expect(tester.widget<Text>(find.text(label)).style!.fontSize, 14);
      }
    },
  );

  testWidgets(
    'login typography, registration and remember target align with fields',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await openLogin(tester);
      expect(tester.widget<Text>(find.text('Welcome!')).style!.fontSize, 26);
      final headings = tester.widgetList<Text>(find.text('Login'));
      expect(headings.any((text) => text.style?.fontSize == 22), isTrue);
      expect(headings.any((text) => text.style?.fontSize == 16), isTrue);
      for (final element in find.byType(TextField).evaluate()) {
        final field = element.widget as TextField;
        expect(field.style!.fontSize, 16);
        expect(field.decoration!.hintStyle!.fontSize, 16);
      }
      final email = tester.getRect(find.byType(TextField).first);
      final icon = tester.getRect(find.byIcon(Icons.check_box_outline_blank));
      final remember = tester.getRect(find.text('Remember Me'));
      expect(icon.left, closeTo(email.left, 0.1));
      expect(remember.left - icon.right, closeTo(12, 0.1));
      expect(remember.center.dy, closeTo(icon.center.dy, 0.1));
      final target = find.widgetWithText(TextButton, 'Remember Me');
      expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(target).width, greaterThanOrEqualTo(44));
      expect(tester.widget<Text>(find.text('Remember Me')).style!.fontSize, 14);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_box), findsOneWidget);
      final button = tester.getRect(
        find.widgetWithText(ElevatedButton, 'Login'),
      );
      expect(button.center.dx, closeTo(180, 0.1));
      expectRegistrationCentered(tester, button.center.dx);
      expect(
        tester.widget<Text>(find.text('Forgot Password?')).style!.fontSize,
        14,
      );
      expect(find.text('Forget Password?'), findsNothing);
    },
  );

  testWidgets('validation retains readable existing fourteen pixel messages', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await openLogin(tester);
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    final message = find.text('Please enter your email.');
    expect(DefaultTextStyle.of(tester.element(message)).style.fontSize, 14);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('both auth screens wrap and scroll at text scale $scale', (
      tester,
    ) async {
      phoneSize(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Register here.'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.widgetWithText(ElevatedButton, 'Login')).height,
        greaterThanOrEqualTo(44),
      );
    });
  }

  testWidgets('busy auth buttons remain readable at twice the text size', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                buildLoginButton(width: 133, busy: true, onPressed: () {}),
                buildGoogleSection(busy: true, onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Please wait...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
