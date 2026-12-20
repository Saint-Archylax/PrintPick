import 'dart:io';

import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class LocalPrintFile {
  const LocalPrintFile({
    required this.file,
    required this.name,
    required this.format,
    required this.size,
    this.pageCount,
  });

  final File file;
  final String name;
  final String format;
  final int size;
  final int? pageCount;

  String get sizeLabel {
    if (size < 1024) return '$size bytes';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(2)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String get information => '$format · $sizeLabel';
}

Future<LocalPrintFile?> pickPrintDocument() async {
  //browse one document
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf', 'doc', 'docx'],
    allowMultiple: false,
    withData: false,
    compressionQuality: 0,
  );
  if (result == null || result.files.isEmpty) return null;
  final picked = result.files.single;
  return readPrintFile(picked.path, picked.name, [
    'pdf',
    'doc',
    'docx',
  ], countPages: true);
}

Future<LocalPrintFile?> pickPrintPhoto() async {
  //choose from gallery
  final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (picked == null) return null;
  return readPrintFile(picked.path, picked.name, ['jpg', 'jpeg', 'png']);
}

Future<LocalPrintFile> readPrintFile(
  String? path,
  String name,
  List<String> extensions, {
  bool countPages = false,
}) async {
  //check file format
  final extension = name.contains('.')
      ? name.split('.').last.toLowerCase()
      : '';
  if (!extensions.contains(extension)) {
    throw FormatException(
      'Choose a ${extensions.join(', ').toUpperCase()} file.',
    );
  }
  if (path == null || path.isEmpty) {
    throw const FormatException(
      'This file is unavailable. Choose another file.',
    );
  }
  final file = File(path);
  final size = await file.length();
  //check local access
  final reader = await file.open();
  await reader.close();
  int? pages;
  if (countPages && extension == 'pdf' && size > 0) {
    const channel = MethodChannel('com.archyl.printpick/pdf');
    try {
      final count = await channel.invokeMethod<int>('pageCount', path);
      if (count != null && count > 0) pages = count;
    } on PlatformException {
      pages = null;
    } on MissingPluginException {
      pages = null;
    }
  }
  return LocalPrintFile(
    pageCount: pages,
    file: file,
    name: name,
    format: extension.toUpperCase(),
    size: size,
  );
}
