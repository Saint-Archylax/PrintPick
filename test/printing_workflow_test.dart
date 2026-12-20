import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/local_print_file.dart';
import 'package:printpick/printing_draft.dart';
import 'package:printpick/printing_preferences.dart';
import 'package:printpick/printing_review.dart';
import 'package:printpick/printing_confirmation.dart';

import 'package:printpick/select_service.dart';

import 'customer_test.dart' show pumpCustomer, TestOrders;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

Future<void> pressWorkflow(
  WidgetTester tester,
  String label, {
  int taps = 1,
}) async {
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
      .clearSnackBars();
  await tester.pumpAndSettle();
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  if (label.startsWith('Choose Pickup') || label.contains('-')) {
    await tester.tap(target);
    await tester.pumpAndSettle();
    return;
  }
  await tester.runAsync(() async {
    for (int tap = 0; tap < taps; tap++) {
      await tester.tap(target);
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
  });
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late LocalPrintFile document;
  late LocalPrintFile photo;
  Object? documentResult;
  String? photoResult;
  const documentChannel = MethodChannel(
    'miguelruivo.flutter.plugins.filepicker',
    JSONMethodCodec(),
  );
  const photoChannel = MethodChannel('plugins.flutter.io/image_picker');

  setUpAll(() async {
    await loadAndroidFonts();
    directory = await Directory.systemTemp.createTemp('printpick-phase5-');
    final file = await File('${directory.path}/actual-document.pdf')
        .writeAsString('local test bytes');
    document = await readPrintFile(file.path, 'actual-document.pdf', ['pdf']);
    final image = await File('assets/images/google_logo.png')
        .copy('${directory.path}${Platform.pathSeparator}prepared.png');
    photo = await readPrintFile(image.path, 'prepared.png', ['png']);
  });
  //retain image fixtures under the generated build cache

  int? pdfCount;
  const pdf = MethodChannel('com.archyl.printpick/pdf');
  setUp(() {
    pdfCount = 10;
    documentResult = null;
    photoResult = null;
    FilePickerIO.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pdf, (call) async {
      expect(call.method, 'pageCount');
      return pdfCount;
    });
    messenger.setMockMethodCallHandler(
      documentChannel,
      (_) async => documentResult,
    );
    messenger.setMockMethodCallHandler(photoChannel, (_) async => photoResult);
  });
  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pdf, null);
    messenger.setMockMethodCallHandler(documentChannel, null);
    messenger.setMockMethodCallHandler(photoChannel, null);
  });

  testWidgets('inline QR and replace fictional gallery proof', (tester) async {
    phoneSize(tester, const Size(320, 568));
    final draft = PrintingDraft(file: photo, picture: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPrintPickTheme(),
        home: PrintingReviewPage(draft: draft),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pumpAndSettle();
    await pressWorkflow(tester, 'Online Payment');
    expect(draft.provider, 'MariBank');
    expect(find.text('GCash · Unavailable'), findsOneWidget);
    expect(find.text('₱40.00'), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is Image && w.semanticLabel == 'MariBank payment QR',
      ),
      findsOneWidget,
    );
    photoResult = photo.file.path;
    await pressWorkflow(tester, 'Choose Screenshot');
    expect(draft.proof.photo, isNotNull);
    expect(draft.paymentError, isNotNull);
    draft.proof.confirmed = true;
    await pressWorkflow(tester, 'Replace Screenshot');
    expect(draft.proof.confirmed, isFalse);
    await pressWorkflow(tester, 'Pay at Shop');
    expect(draft.proof.photo, isNull);
    expect(draft.online, isFalse);
    expect(tester.takeException(), isNull);
  });

  test('unknown Word total stays pay at shop', () {
    final draft = PrintingDraft(
      file: LocalPrintFile(
        file: document.file,
        name: 'test.docx',
        format: 'DOCX',
        size: 12,
      ),
      picture: false,
    );
    draft.choosePayment(true, bank: 'MariBank');
    expect(draft.online, isFalse);
    expect(draft.total, isNull);
  });

  test('paper and color rates use counted PDF pages', () async {
    final counted = await readPrintFile(document.file.path, document.name, [
      'pdf',
    ], countPages: true);
    expect(counted.pageCount, 10);
    final draft = PrintingDraft(file: counted, picture: false)..quantity = 2;
    for (final size in ['Short', 'A4', 'Long']) {
      draft.paperSize = size;
      draft.printingType = 'Black & White';
      expect(draft.total, size == 'Long' ? 80 : 60);
      draft.printingType = 'Colored';
      expect(draft.total, size == 'Long' ? 120 : 100);
    }
    draft.quantity = 0;
    expect(draft.preferenceError, isNotNull);
    draft.quantity = 1;
    draft.paperSize = null;
    expect(draft.preferenceError, isNotNull);
  });
  test('Word and uncountable PDFs show rate only', () async {
    for (final ext in ['doc', 'docx', 'pdf']) {
      pdfCount = null;
      final file = await readPrintFile(document.file.path, 'file.$ext', [
        ext,
      ], countPages: true);
      final draft = PrintingDraft(file: file, picture: false);
      expect(draft.total, isNull);
      expect(draft.totalUnits, isNull);
      expect(draft.rate, 3);
      expect(draft.preferenceError, isNull);
    }
  });
  test('photo package quantities and rates', () {
    final draft = PrintingDraft(file: photo, picture: true)..quantity = 2;
    for (final size in ['1×1 inch', '2×2 inches', 'Mixed Package']) {
      draft.pictureSize = size;
      expect(draft.totalUnits, size == '1×1 inch' ? 16 : 8);
      expect(
        draft.total,
        size == '1×1 inch'
            ? 60
            : size == '2×2 inches'
            ? 80
            : 100,
      );
    }
    expect(packageContents('Mixed Package'), 'Two 1×1 and two 2×2 photos');
  });
  test('24 hour schedule accepts future dates only', () {
    final now = DateTime(2026, 12, 18, 12);
    final draft = PrintingDraft(file: document, picture: false);
    expect(draft.scheduleError(now), isNotNull);
    draft.pickupDate = DateTime(2026, 12, 18);
    expect(draft.scheduleError(now), isNotNull);
    for (final hour in [0, 11, 12]) {
      draft.pickupTime = TimeOfDay(hour: hour, minute: 0);
      expect(draft.scheduleError(now), isNotNull);
    }
    draft.pickupTime = const TimeOfDay(hour: 12, minute: 1);
    expect(draft.scheduleError(now), isNull);
    draft.pickupTime = const TimeOfDay(hour: 23, minute: 59);
    expect(draft.scheduleError(now), isNull);
    expect(draft.timeLabel, '23:59');
    draft.pickupDate = DateTime(2026, 12, 19);
    expect(draft.pickupDate!.weekday, DateTime.saturday);
    draft.pickupTime = const TimeOfDay(hour: 0, minute: 0);
    expect(draft.scheduleError(now), isNull);
    expect(draft.timeLabel, '00:00');
    draft.pickupDate = DateTime(2040);
    expect(draft.scheduleError(now), isNull);
    draft.pickupDate = DateTime(2026, 12, 17);
    expect(draft.scheduleError(now), isNotNull);
  });

  test('missing or changed file is rejected before progression', () async {
    final changed = await File('${directory.path}/changed.pdf')
        .writeAsString('before');
    final draft = PrintingDraft(
      file: await readPrintFile(changed.path, 'changed.pdf', ['pdf']),
      picture: false,
    );
    await changed.writeAsString('different length');
    await expectLater(draft.checkFile(), throwsFormatException);
    await changed.delete();
    await expectLater(draft.checkFile(), throwsA(isA<FileSystemException>()));
  });

  for (final picture in [false, true]) {
    testWidgets('mock picker through review and home for picture=$picture', (
      tester,
    ) async {
      phoneSize(tester, const Size(360, 800));
      if (picture) {
        photoResult = photo.file.path;
      } else {
        documentResult = [
          {
            'path': document.file.path,
            'name': document.name,
            'size': document.size,
            'bytes': null,
          },
        ];
      }
      final service = TestOrders();
      await pumpCustomer(tester, service: service);
      await pressWorkflow(tester, 'Start Printing Order');
      await pressWorkflow(tester, picture ? 'Choose Photo' : 'Choose Document');
      expect(find.byType(PrintingPreferencesPage), findsOneWidget);
      final draft = tester
          .widget<PrintingPreferencesPage>(find.byType(PrintingPreferencesPage))
          .draft;
      expect(draft.file.name, picture ? photo.name : document.name);
      if (picture) {
        await pressWorkflow(tester, '1×1 inch');
        expect(find.byType(Image), findsNWidgets(9));
        await pressWorkflow(tester, 'Mixed Package');
        expect(find.byType(Image), findsNWidgets(5));
      } else {
        expect(
          find.image(const AssetImage('assets/images/file-pdf.png')),
          findsOneWidget,
        );
        expect(find.text('Estimated Page Count'), findsNothing);
        await pressWorkflow(tester, 'Long');
        await pressWorkflow(tester, 'Colored');
      }
      for (final label in [
        'Increase quantity',
        'Decrease quantity',
        'Increase quantity',
      ]) {
        await tester.ensureVisible(find.byTooltip(label));
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
      }
      final amount = printingMoney(picture ? 100 : 120);
      expect(find.text(amount), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        'Keep my original layout.',
      );
      await pressWorkflow(tester, 'Continue to Review');
      expect(find.text('Keep my original layout.'), findsOneWidget);
      expect(find.text(amount), findsOneWidget);
      await pressWorkflow(tester, 'Confirm Order');
      expect(find.text('Choose a pickup date.'), findsOneWidget);
      await pressWorkflow(tester, 'Choose Pickup Date');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a pickup time.'), findsOneWidget);
      await pressWorkflow(tester, 'Choose Pickup Time');
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(draft.pickupTime, isNull);
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '00');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        find.text('Choose a future pickup date and time.'),
        findsOneWidget,
      );
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await pressWorkflow(tester, printingDate(draft.pickupDate!));
      if (tomorrow.day == 1) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('${tomorrow.day}').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a future pickup date and time.'), findsNothing);
      final time = draft.timeLabel;
      await pressWorkflow(tester, 'Edit');
      await pressWorkflow(tester, 'Continue to Review');
      expect(find.text(printingDate(tomorrow)), findsOneWidget);
      expect(find.text(time), findsOneWidget);
      await tester.runAsync(() async {
        await tester.binding.handlePopRoute();
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pumpAndSettle();
      await pressWorkflow(tester, 'Continue to Review');
      await pressWorkflow(tester, 'Confirm Order');
      expect(service.submissions, 0);
      expect(find.text('I confirm this is a test file.'), findsOneWidget);
      expect(
        find.text('Anyone with the link may access this file.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      service.fail = true;
      await pressWorkflow(tester, 'Confirm Order');
      expect(find.byType(PrintingReviewPage), findsOneWidget);
      expect(find.text('Order Submitted'), findsNothing);
      service.fail = false;
      await pressWorkflow(tester, 'Confirm Order', taps: 2);
      expect(service.submissions, 2);
      expect(find.text('ORD-TESTORDE'), findsOneWidget);
      expect(find.text('Order Submitted'), findsOneWidget);
      expect(find.text(amount), findsOneWidget);
      expect(find.text('${printingDate(tomorrow)} · $time'), findsOneWidget);
      await pressWorkflow(tester, 'Back to Home');
      expect(find.text('Welcome back, Archyl!'), findsOneWidget);
      expect(find.byType(PrintingPreferencesPage), findsNothing);
      expect(find.byType(SelectServicePage), findsNothing);
      expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
        isFalse,
      );

      expect(tester.takeException(), isNull);
    });
  }

  for (final picture in [false, true]) {
    testWidgets(
      'preferences replacement and cancellation for picture=$picture',
      (tester) async {
        phoneSize(tester, const Size(360, 800));
        final original = picture ? photo : document;
        final draft = PrintingDraft(file: original, picture: picture)
          ..instructions = 'Keep this instruction';
        await tester.pumpWidget(
          MaterialApp(
            theme: buildPrintPickTheme(),
            home: PrintingPreferencesPage(draft: draft),
          ),
        );
        await tester.pumpAndSettle();
        final label = picture ? 'Change Photo' : 'Replace File';
        await pressWorkflow(tester, label);
        expect(draft.file, same(original));
        if (picture) {
          final replacement = await tester.runAsync(
            () => photo.file.copy(
              '${directory.path}${Platform.pathSeparator}replacement.png',
            ),
          );
          photoResult = replacement!.path;
        } else {
          documentResult = [
            {
              'path': document.file.path,
              'name': 'replacement.docx',
              'size': document.size,
              'bytes': null,
            },
          ];
        }
        await pressWorkflow(tester, label);
        expect(
          draft.file.name,
          picture ? 'replacement.png' : 'replacement.docx',
        );
        expect(draft.file.size, original.size);
        expect(draft.instructions, 'Keep this instruction');
        if (!picture) {
          expect(draft.total, isNull);
          expect(
            find.image(const AssetImage('assets/images/file-word.png')),
            findsOneWidget,
          );
          expect(find.text('Total Amount'), findsNothing);
        }
        final selected = draft.file;
        documentResult = null;
        photoResult = null;
        await pressWorkflow(tester, label);
        expect(draft.file, same(selected));
        expect(tester.takeException(), isNull);
      },
    );
    for (final size in [
      const Size(320, 568),
      const Size(360, 800),
      const Size(393, 873),
      const Size(430, 932),
    ]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'all workflow stages scroll at $size scale=$scale picture=$picture',
          (tester) async {
            phoneSize(tester, size);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            tester.view.viewInsets = const FakeViewPadding(bottom: 280);
            addTearDown(tester.view.resetViewInsets);
            final draft =
                PrintingDraft(
                    file: picture ? photo : document,
                    picture: picture,
                  )
                  ..instructions = 'A long instruction. ' * 20
                  ..pickupDate = DateTime.now().add(const Duration(days: 1))
                  ..pickupTime = const TimeOfDay(hour: 13, minute: 0);
            for (final page in <Widget>[
              PrintingPreferencesPage(draft: draft),
              PrintingReviewPage(draft: draft),
              PrintingConfirmationPage(
                draft: draft,
                reference: "testOrderReference01",
              ),
            ]) {
              await tester.pumpWidget(
                MaterialApp(theme: buildPrintPickTheme(), home: page),
              );
              await tester.pumpAndSettle();
              final last = page is PrintingPreferencesPage
                  ? 'Continue to Review'
                  : page is PrintingReviewPage
                  ? 'Confirm Order'
                  : 'Back to Home';
              await tester.ensureVisible(find.text(last));
              await tester.pumpAndSettle();
              expect(
                tester.getBottomRight(find.text(last)).dy,
                lessThanOrEqualTo(size.height - 280),
              );
              expect(tester.takeException(), isNull);
            }
          },
        );
      }
    }
  }
}
