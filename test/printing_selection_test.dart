import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printpick/auth_widgets.dart';
import 'package:printpick/local_print_file.dart';

import 'package:printpick/select_service.dart';
import 'package:printpick/printing_preferences.dart';

import 'customer_test.dart' show pumpCustomer, navigate;
import 'widget_test.dart' show loadAndroidFonts, phoneSize;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late File document;
  late File picture;
  Object? fileResponse;
  String? imageResponse;
  Completer<Object?>? pendingFile;
  Completer<String?>? pendingImage;
  bool failFile = false;
  bool failImage = false;
  final fileCalls = <MethodCall>[];
  final imageCalls = <MethodCall>[];
  const fileChannel = MethodChannel(
    'miguelruivo.flutter.plugins.filepicker',
    JSONMethodCodec(),
  );
  const imageChannel = MethodChannel('plugins.flutter.io/image_picker');

  setUpAll(() async {
    await loadAndroidFonts();
    directory = await Directory.systemTemp.createTemp(
      'printpick-selection-test-',
    );
    document = await File('${directory.path}/Research Paper.DOCX')
        .writeAsString('test document');
    picture = await File('assets/images/google_logo.png')
        .copy('${directory.path}${Platform.pathSeparator}prepared-id.png');
  });

  tearDownAll(() async => directory.delete(recursive: true));

  setUp(() {
    pendingFile = null;
    pendingImage = null;
    fileResponse = null;
    imageResponse = null;
    failFile = false;
    failImage = false;
    fileCalls.clear();
    imageCalls.clear();
    FilePickerIO.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(fileChannel, (call) async {
      fileCalls.add(call);
      if (failFile) throw PlatformException(code: 'unavailable');
      return pendingFile == null ? fileResponse : await pendingFile!.future;
    });
    messenger.setMockMethodCallHandler(imageChannel, (call) async {
      imageCalls.add(call);
      if (failImage) throw PlatformException(code: 'photo_access_denied');
      return pendingImage == null ? imageResponse : await pendingImage!.future;
    });
  });

  Future<void> openPage(
    WidgetTester tester,
    Widget page, {
    double scale = 1,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(theme: buildPrintPickTheme(), home: page),
    );
    await tester.pumpAndSettle();
  }

  Future<void> select(WidgetTester tester, String label) async {
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(label));
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
    if (find.byType(PrintingPreferencesPage).evaluate().isNotEmpty) {
      await tester.binding.handlePopRoute();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }
  }

  List<Map<String, Object?>> resultFor(File file, String name) => [
    {'path': file.path, 'name': name, 'size': file.lengthSync(), 'bytes': null},
  ];

  test(
    'local metadata accepts supported case variants and real byte length',
    () async {
      for (final format in ['pdf', 'DOC', 'Docx']) {
        final selected = await readPrintFile(
          document.path,
          'my document.$format',
          ['pdf', 'doc', 'docx'],
        );
        expect(selected.size, await document.length());
        expect(selected.format, format.toUpperCase());
        expect(selected.information, isNot(contains('pages')));
      }
      for (final format in ['JPG', 'jpeg', 'png']) {
        final selected = await readPrintFile(picture.path, 'id.$format', [
          'jpg',
          'jpeg',
          'png',
        ]);
        expect(selected.size, await picture.length());
      }
      for (final name in ['wrong.exe', 'no-extension', 'wrong.pdf.exe']) {
        await expectLater(
          readPrintFile(document.path, name, ['pdf', 'doc', 'docx']),
          throwsFormatException,
        );
      }
      await expectLater(
        readPrintFile(null, 'missing.pdf', ['pdf']),
        throwsFormatException,
      );
      await expectLater(
        readPrintFile('${directory.path}/missing.pdf', 'missing.pdf', ['pdf']),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  testWidgets(
    'home opens service and every action selects directly without another route',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await pumpCustomer(tester);
      await tester.tap(find.text('Start Printing Order'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectServicePage), findsOneWidget);
      expect(find.text('History'), findsNothing);
      await select(tester, 'Choose Document');
      expect(fileCalls.length, 1);
      expect(imageCalls, isEmpty);
      expect(find.text('Select Document'), findsNothing);
      expect(find.text('New Printing Order'), findsOneWidget);
      await select(tester, 'Choose Photo');
      expect(imageCalls.length, 1);
      expect(fileCalls.length, 1);
      expect(find.text('Select ID Picture'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      await select(tester, 'Document Printing');
      expect(fileCalls.length, 2);
      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pumpAndSettle();
      expect(fileCalls.length, 3);
      await select(tester, 'ID Picture Printing');
      expect(imageCalls.length, 2);
      await tester.tap(find.byIcon(Icons.chevron_right).last);
      await tester.pumpAndSettle();
      expect(imageCalls.length, 3);
      expect(find.byType(SelectServicePage), findsOneWidget);
      await tester.tap(find.text('New Printing Order'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Archyl!'), findsOneWidget);
      await navigate(tester, 'Orders');
      expect(find.text('My Orders'), findsOneWidget);
      await navigate(tester, 'History');
      expect(find.text('Order History'), findsOneWidget);
      await navigate(tester, 'Home');
      await tester.tap(find.text('Start Printing Order'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Archyl!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'document picker retains actual metadata and reference through cancel errors and replacement',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await openPage(tester, const SelectServicePage());
      expect(find.textContaining('Selected:'), findsNothing);
      await select(tester, 'Choose Document');
      expect(find.textContaining('Selected:'), findsNothing);
      expect(find.byType(SelectServicePage), findsOneWidget);
      fileResponse = resultFor(document, 'Research Paper.DOCX');
      await select(tester, 'Choose Document');
      expect(fileCalls.length, 2);
      expect(find.text('Selected: Research Paper.DOCX'), findsOneWidget);
      expect(find.textContaining('DOCX ·'), findsOneWidget);
      expect(find.textContaining('pages'), findsNothing);
      final dynamic state = tester.state(find.byType(SelectServicePage));
      expect(state.selectedDocument.file.path, document.path);
      expect(
        state.selectedDocument.size,
        await tester.runAsync(document.length),
      );
      expect(fileCalls.last.method, 'custom');
      expect(fileCalls.last.arguments['allowedExtensions'], [
        'pdf',
        'doc',
        'docx',
      ]);
      expect(fileCalls.last.arguments['allowMultipleSelection'], isFalse);
      expect(fileCalls.last.arguments['withData'], isFalse);
      expect(fileCalls.last.arguments['compressionQuality'], 0);
      fileResponse = null;
      await select(tester, 'Choose Document');
      expect(find.text('Selected: Research Paper.DOCX'), findsOneWidget);
      fileResponse = resultFor(document, 'bad.exe');
      await select(tester, 'Choose Document');
      expect(find.text('Choose a PDF, DOC, DOCX file.'), findsOneWidget);
      expect(find.text('Selected: Research Paper.DOCX'), findsOneWidget);
      failFile = true;
      await select(tester, 'Choose Document');
      expect(
        find.textContaining('Unable to read this document'),
        findsOneWidget,
      );
      failFile = false;
      fileResponse = [
        {
          'path': '${directory.path}/missing.pdf',
          'name': 'missing.pdf',
          'size': 1,
        },
      ];
      await select(tester, 'Choose Document');
      expect(find.text('Selected: Research Paper.DOCX'), findsOneWidget);
      fileResponse = [
        {'path': null, 'name': 'unavailable.pdf', 'size': 1},
      ];
      await select(tester, 'Choose Document');
      expect(
        find.text('This file is unavailable. Choose another file.'),
        findsOneWidget,
      );
      for (final extension in ['PDF', 'doc', 'DOCX']) {
        fileResponse = resultFor(document, 'replacement.$extension');
        await select(tester, 'Choose Document');
        expect(find.text('Selected: replacement.$extension'), findsOneWidget);
      }
      expect(find.text('Selected: Research Paper.DOCX'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'photo button opens only gallery and preserves image bytes and valid selection',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      final before = await tester.runAsync(picture.readAsBytes);
      await openPage(tester, const SelectServicePage());
      await select(tester, 'Choose Photo');
      expect(find.textContaining('Selected:'), findsNothing);
      imageResponse = picture.path;
      await select(tester, 'Choose Photo');
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      final dynamic state = tester.state(find.byType(SelectServicePage));
      expect(state.selectedPhoto.file.path, picture.path);
      expect(state.selectedPhoto.size, await tester.runAsync(picture.length));
      expect(imageCalls.length, 2);
      expect(imageCalls.last.method, 'pickImage');
      expect(imageCalls.last.arguments['source'], 1);
      expect(imageCalls.last.arguments['maxWidth'], isNull);
      expect(imageCalls.last.arguments['maxHeight'], isNull);
      expect(imageCalls.last.arguments['imageQuality'], isNull);
      imageResponse = null;
      await select(tester, 'Choose Photo');
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      failImage = true;
      await select(tester, 'Choose Photo');
      expect(
        find.textContaining('Unable to read this picture'),
        findsOneWidget,
      );
      failImage = false;
      imageResponse = '${directory.path}${Platform.pathSeparator}missing.png';
      await select(tester, 'Choose Photo');
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      imageResponse = document.path;
      await select(tester, 'Choose Photo');
      expect(find.text('Choose a JPG, JPEG, PNG file.'), findsOneWidget);
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      for (final extension in ['JPG', 'jpeg', 'PNG']) {
        final file = await tester.runAsync(
          () => picture.copy(
            '${directory.path}${Platform.pathSeparator}replacement.$extension',
          ),
        );
        imageResponse = file!.path;
        await select(tester, 'Choose Photo');
        expect(find.text('Selected: replacement.$extension'), findsOneWidget);
      }
      expect(fileCalls, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      expect(await tester.runAsync(picture.readAsBytes), before);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'document and photo state coexist and replacement changes only its service',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await openPage(tester, const SelectServicePage());
      fileResponse = resultFor(document, 'first.pdf');
      await select(tester, 'Choose Document');
      imageResponse = picture.path;
      await select(tester, 'Choose Photo');
      expect(find.text('Selected: first.pdf'), findsOneWidget);
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      fileResponse = resultFor(document, 'second.doc');
      await select(tester, 'Choose Document');
      expect(find.text('Selected: second.doc'), findsOneWidget);
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      imageResponse = null;
      await select(tester, 'Choose Photo');
      expect(find.text('Selected: second.doc'), findsOneWidget);
      expect(find.text('Selected: prepared-id.png'), findsOneWidget);
      expect(find.byType(SelectServicePage), findsOneWidget);
    },
  );

  for (final photo in [false, true]) {
    testWidgets(
      '${photo ? 'gallery' : 'document'} pending blocks duplicate and cross-service taps',
      (tester) async {
        phoneSize(tester, const Size(360, 800));
        await openPage(tester, const SelectServicePage());
        if (photo) {
          pendingImage = Completer<String?>();
        } else {
          pendingFile = Completer<Object?>();
        }
        await tester.tap(find.text(photo ? 'Choose Photo' : 'Choose Document'));
        await tester.pump();
        expect(fileCalls.length + imageCalls.length, 1);
        for (final label in ['Choose Document', 'Choose Photo']) {
          expect(
            tester
                .widget<ElevatedButton>(
                  find.widgetWithText(ElevatedButton, label),
                )
                .onPressed,
            isNull,
          );
        }
        await tester.tap(find.text('Document Printing'));
        await tester.tap(find.text('ID Picture Printing'));
        await tester.pump();
        expect(fileCalls.length + imageCalls.length, 1);
        if (photo) {
          pendingImage!.complete(null);
        } else {
          pendingFile!.complete(null);
        }
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Choose Document'),
              )
              .onPressed,
          isNotNull,
        );
        expect(find.textContaining('Selected:'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'late native cancellation after leaving service does not update disposed state',
    (tester) async {
      phoneSize(tester, const Size(360, 800));
      await pumpCustomer(tester);
      await tester.tap(find.text('Start Printing Order'));
      await tester.pumpAndSettle();
      pendingFile = Completer<Object?>();
      await tester.tap(find.text('Choose Document'));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      pendingFile!.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Archyl!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('initial service appearance matches the approved light theme', (
    tester,
  ) async {
    phoneSize(tester, const Size(360, 800));
    await openPage(tester, const SelectServicePage());
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/service_light.png'),
    );
  });

  testWidgets(
    'both long selection confirmations adapt to large text and keyboard space',
    (tester) async {
      phoneSize(tester, const Size(320, 568));
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetViewInsets);
      await openPage(tester, const SelectServicePage(), scale: 2);
      final name = '${'long_filename_' * 12}.pdf';
      fileResponse = resultFor(document, name);
      await select(tester, 'Choose Document');
      final photoName = '${'long_photo_' * 10}.png';
      final longPhoto = await tester.runAsync(
        () => picture.copy(
          '${directory.path}${Platform.pathSeparator}$photoName',
        ),
      );
      imageResponse = longPhoto!.path;
      await select(tester, 'Choose Photo');
      expect(
        tester.widget<Text>(find.text('Selected: $name')).maxLines,
        isNull,
      );
      expect(
        tester.getSize(find.text('Selected: $name')).width,
        lessThanOrEqualTo(246),
      );
      expect(
        tester.widget<Text>(find.text('Selected: $photoName')).maxLines,
        isNull,
      );
      expect(
        tester.getSize(find.text('Selected: $photoName')).width,
        lessThanOrEqualTo(246),
      );
      final last = find.textContaining('PNG ·').last;
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(last).dy, lessThanOrEqualTo(348));
      expect(tester.takeException(), isNull);
    },
  );
}
