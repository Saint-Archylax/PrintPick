import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_service.dart';
import 'package:printpick/landing.dart';
import 'package:printpick/login.dart';
import 'package:printpick/main.dart';
import 'package:printpick/welcome.dart';

Future<void> openLogin(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
  await tester.pumpAndSettle();
}

void phoneSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> loadAndroidFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  for (final family in ['Roboto', 'Ahem']) {
    final loader = FontLoader(family);
    for (final weight in ['regular']) {
      final file = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/roboto-$weight.ttf',
      );
      loader.addFont(
        Future.value(ByteData.sublistView(await file.readAsBytes())),
      );
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons');
  icons.addFont(
    Future.value(
      ByteData.sublistView(
        await File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
        ).readAsBytes(),
      ),
    ),
  );
  await icons.load();
}

void main() {
  setUpAll(loadAndroidFonts);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
          'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
          (_) async => const StandardMessageCodec().encodeMessage([
            'setup-required',
            'No native configuration in this widget test',
            null,
          ]),
        );
  });

  test('email validation rejects empty and malformed input', () {
    for (final email in [
      '',
      'student',
      '@school.edu',
      'a@b@c.edu',
      'a@.com',
      'a@b.',
      'a b@school.edu',
      'a..b@school.edu',
    ]) {
      expect(validateEmail(email), isNotNull, reason: email);
    }
    expect(validateEmail('student@school.edu'), isNull);
  });

  test('authentication errors are safe and useful', () {
    expect(
      authenticationMessage(FirebaseAuthException(code: 'wrong-password')),
      'The email or password is incorrect.',
    );
    expect(
      authenticationMessage(FirebaseAuthException(code: 'user-not-found')),
      'The email or password is incorrect.',
    );
    expect(
      authenticationMessage(
        FirebaseAuthException(code: 'network-request-failed'),
      ),
      contains('internet connection'),
    );
    expect(
      authenticationMessage(FirebaseAuthException(code: 'email-not-verified')),
      contains('verification link'),
    );
    expect(
      authenticationMessage(
        FirebaseException(plugin: 'firebase_core', code: 'setup-required'),
      ),
      contains('setup is incomplete'),
    );
    expect(
      authenticationMessage(Exception('private diagnostic')),
      isNot(contains('private diagnostic')),
    );
  });

  testWidgets('welcome shows branding and both sign-in choices', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(const MyApp());
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.text('Upload'), findsOneWidget);
    expect(find.text('Print'), findsOneWidget);
    expect(find.text('Pick up'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('welcome opens login and back returns to welcome', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await openLogin(tester);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('Welcome!'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Back to Welcome'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  for (final entry in <String, String>{
    '': 'Please enter your email.',
    'invalid-email': 'Please enter a valid email address.',
    'student@school.edu': 'Please enter your password.',
  }.entries) {
    testWidgets('login validates ${entry.value}', (tester) async {
      phoneSize(tester, const Size(360, 800));
      await openLogin(tester);
      await tester.enterText(find.byType(TextField).first, entry.key);
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.byType(CustomerLandingPage), findsNothing);
    });
  }

  testWidgets('password reset requires a valid email', (tester) async {
    phoneSize(tester, const Size(360, 800));
    await openLogin(tester);
    await tester.ensureVisible(find.text('Forgot Password?'));
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid email above to request a reset link.'),
      findsOneWidget,
    );
  });

  testWidgets('remember me is explicitly a local preference preview', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await openLogin(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Remember Me'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.text('This preference is not saved yet.'), findsOneWidget);
  });

  testWidgets('registration link shows availability', (tester) async {
    phoneSize(tester, const Size(360, 800));
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Register here.'));
    await tester.pumpAndSettle();
    expect(find.text('Registration is currently unavailable.'), findsOneWidget);
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  for (final onLogin in [false, true]) {
    testWidgets(
      'missing Google configuration never enters landing on ${onLogin ? 'login' : 'welcome'}',
      (tester) async {
        phoneSize(tester, const Size(360, 800));
        AuthService.firebaseReady = false;
        if (onLogin) {
          await openLogin(tester);
        } else {
          await tester.pumpWidget(const MyApp());
        }
        await tester.ensureVisible(find.text('Continue with Google'));
        final logs = <String>[];
        final originalPrint = debugPrint;
        try {
          debugPrint = (String? message, {int? wrapWidth}) {
            if (message != null) logs.add(message);
          };
          await tester.tap(find.text('Continue with Google'));
          await tester.pumpAndSettle();
        } finally {
          debugPrint = originalPrint;
        }
        final screen = onLogin ? 'login' : 'welcome';
        expect(
          logs,
          containsAllInOrder([
            '[PrintPick GoogleAuth] stage=$screen.button event=pressed',
            '[PrintPick GoogleAuth] stage=signInWithGoogle event=start',
            startsWith(
              '[PrintPick GoogleAuth] stage=firebase.initialize event=error',
            ),
          ]),
        );
        expect(
          find.text(
            'Sign-in setup is incomplete. Please complete the app setup.',
          ),
          findsOneWidget,
        );
        expect(find.byType(CustomerLandingPage), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );
  }

  testWidgets('missing email configuration never enters landing', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    AuthService.firebaseReady = false;
    await openLogin(tester);
    await tester.enterText(find.byType(TextField).first, 'student@school.edu');
    await tester.enterText(find.byType(TextField).at(1), 'test-only-password');
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sign-in setup is incomplete. Please complete the app setup.'),
      findsOneWidget,
    );
    expect(find.byType(CustomerLandingPage), findsNothing);
  });

  for (final size in [const Size(360, 800), const Size(320, 568)]) {
    testWidgets('both screens scroll without overflow at $size with keyboard', (
      tester,
    ) async {
      phoneSize(tester, size);
      await tester.pumpWidget(const MyApp());
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Continue with Google'));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('both screens fit a small phone with larger text', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const MyApp());
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Continue with Google'));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
