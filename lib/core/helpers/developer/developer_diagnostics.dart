import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/developer/developer_books.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/resources/open_library_service.dart';

class DeveloperDiagnostics {
  static const _maxExamples = 10;

  static Future<String> getDebugInfo({required String appLocale}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final databaseVersion = await bookCubit.getDatabaseVersion();
    final books = await bookCubit.getAllBooksIncludingDeleted();
    final generatedBooks = await DeveloperBooks.getGeneratedBooks();
    final coverFiles = DeveloperBooks.coverFiles();
    final coversSize = coverFiles.fold<int>(
      0,
      (size, file) => size + file.lengthSync(),
    );

    final report = StringBuffer()
      ..writeln('App version: ${packageInfo.version} '
          '(${packageInfo.buildNumber})')
      ..writeln('Platform: ${Platform.operatingSystem} '
          '${Platform.operatingSystemVersion}')
      ..writeln('App locale: $appLocale')
      ..writeln('Device locale: ${Platform.localeName}')
      ..writeln('Date format: ${dateFormat.pattern}')
      ..writeln('Database version: $databaseVersion')
      ..writeln('Books: ${books.length}');

    for (final status in BookStatus.values) {
      final count =
          books.where((book) => !book.deleted && book.status == status).length;
      report.writeln('  ${status.name}: $count');
    }

    report
      ..writeln('  deleted: ${books.where((book) => book.deleted).length}')
      ..writeln('  generated: ${generatedBooks.length}')
      ..writeln('Cover files: ${coverFiles.length} '
          '(${_formatSize(coversSize)})')
      ..writeln('Documents: ${appDocumentsDirectory.path}')
      ..writeln('Temp: ${appTempDirectory.path}');

    return report.toString().trim();
  }

  static Future<String> checkIntegrity() async {
    final books = await bookCubit.getAllBooksIncludingDeleted();
    final bookIDs = books.map((book) => book.id).toSet();

    final missingCovers = books
        .where((book) => book.hasCover && !_coverFile(book.id).existsSync())
        .map(_describe)
        .toList();

    final orphanCovers = DeveloperBooks.coverFiles()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => !bookIDs.contains(int.tryParse(name.split('.')[0])))
        .toList();

    final finishBeforeStart = books
        .where((book) => book.readings.any((reading) =>
            reading.startDate != null &&
            reading.finishDate != null &&
            reading.finishDate!.isBefore(reading.startDate!)))
        .map(_describe)
        .toList();

    final duplicates = List<String>.empty(growable: true);
    final seen = <String>{};
    for (final book in books) {
      final key = '${book.title.trim().toLowerCase()}|'
          '${book.author.trim().toLowerCase()}';
      if (!seen.add(key)) duplicates.add(_describe(book));
    }

    final report = StringBuffer()..writeln('Books checked: ${books.length}');
    _writeProblems(report, 'Cover flag set, file missing', missingCovers);
    _writeProblems(report, 'Cover files without a book', orphanCovers);
    _writeProblems(report, 'Finish date before start date', finishBeforeStart);
    _writeProblems(report, 'Duplicate title and author', duplicates);

    return report.toString().trim();
  }

  static Future<String> checkOpenLibrary() async {
    final uri = Uri.parse(
      '${OpenLibraryService.baseUrl}/search.json?q=dune&limit=1&fields=key',
    );
    final stopwatch = Stopwatch()..start();

    try {
      final response = await get(uri).timeout(
        const Duration(seconds: 20),
      );
      stopwatch.stop();

      return 'GET ${uri.path}\n'
          'Status: ${response.statusCode}\n'
          'Time: ${stopwatch.elapsedMilliseconds} ms\n'
          'Response size: ${_formatSize(response.bodyBytes.length)}';
    } catch (error) {
      stopwatch.stop();

      return 'GET ${uri.path}\n'
          'Failed after ${stopwatch.elapsedMilliseconds} ms\n'
          'Error: $error';
    }
  }

  // reads a backup like the restore does, but imports nothing
  static Future<String?> checkBackupFile() async {
    String name;
    Uint8List bytes;

    if (Platform.isAndroid) {
      final pickedFile = await SafUtil().pickFile();
      if (pickedFile == null) return null;

      name = pickedFile.name;
      bytes = await SafStream().readFileBytes(pickedFile.uri);
    } else {
      final pickedFile = await FilePicker.pickFile();
      if (pickedFile == null) return null;

      name = pickedFile.name;
      bytes = await pickedFile.readAsBytes();
    }

    return _analyzeBackup(name, bytes);
  }

  static Future<String> clearImageCache() async {
    final memoryImages = imageCache.currentSize;

    DeveloperBooks.clearMemoryImageCache();
    await DefaultCacheManager().emptyCache();

    return 'Removed $memoryImages images from memory '
        'and emptied the network image cache';
  }

  static String _analyzeBackup(String name, Uint8List bytes) {
    final report = StringBuffer()
      ..writeln('File: $name')
      ..writeln('Size: ${_formatSize(bytes.length)}');

    // like the restore, only Android recognizes v3/v4 backups by file name
    if (Platform.isAndroid &&
        (name.contains('Openreads-4-') || name.contains('openreads_3_'))) {
      report.writeln('Legacy backup (v3/v4, recognized by the file name), '
          'contents not checked');
      return report.toString().trim();
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, throwOnError: true);
    } catch (error) {
      report.writeln('Not a valid zip file: $error');
      return report.toString().trim();
    }

    final fileNames = archive.files
        .where((file) => file.isFile)
        .map((file) => file.name)
        .toSet();
    report.writeln('Files in archive: ${fileNames.length}');

    final infoFile = archive.findFile('info.txt');
    if (infoFile == null) {
      report.writeln('info.txt missing, restore rejects the file');
    } else {
      final info = utf8.decode(infoFile.content, allowMalformed: true);
      report.writeln('info.txt: ${info.trim().replaceAll('\n', ', ')}');

      final lines = info.split('\n');
      final version = lines.length > 1 && lines[1].contains(': ')
          ? int.tryParse(lines[1].split(': ')[1])
          : null;
      report.writeln(version == 5
          ? 'Backup version: 5'
          : 'Backup version not recognized, restore rejects the file');
    }

    final booksFile = archive.findFile('books.backup');
    if (booksFile == null) {
      report.writeln('books.backup missing');
      return report.toString().trim();
    }

    // restore reads it with readAsStringSync, which fails on invalid UTF-8
    final String booksData;
    try {
      booksData =
          utf8.decode(booksFile.content).replaceAll('}|||||{', '}@@@@@{');
    } on FormatException catch (error) {
      report.writeln('books.backup is not valid UTF-8, restore fails: $error');
      return report.toString().trim();
    }

    final books = List<Book>.empty(growable: true);
    final errors = List<String>.empty(growable: true);

    for (final bookString in booksData.split('@@@@@')) {
      try {
        books.add(Book.fromJSON(jsonDecode(bookString)));
      } catch (error) {
        errors.add('$error');
      }
    }

    final coverNames = fileNames.where((name) => name.endsWith('.jpg'));
    final missingCovers = books
        .where((book) => book.hasCover && !fileNames.contains('${book.id}.jpg'))
        .map(_describe)
        .toList();

    report
      ..writeln('Books: ${books.length}')
      ..writeln('  deleted: ${books.where((book) => book.deleted).length}')
      ..writeln('  with cover: ${books.where((book) => book.hasCover).length}')
      ..writeln('Cover files: ${coverNames.length}')
      ..writeln('Challenges: ${fileNames.contains('challenges.backup')}');

    _writeProblems(report, 'Books that failed to parse', errors);
    _writeProblems(
      report,
      'Cover flag set, file missing (book will not be restored)',
      missingCovers,
    );

    return report.toString().trim();
  }

  static void _writeProblems(
    StringBuffer report,
    String title,
    List<String> problems,
  ) {
    report.writeln('$title: ${problems.length}');

    for (final problem in problems.take(_maxExamples)) {
      report.writeln('  - $problem');
    }
    if (problems.length > _maxExamples) {
      report.writeln('  ...and ${problems.length - _maxExamples} more');
    }
  }

  static String _describe(Book book) => '#${book.id} ${book.title}';

  static File _coverFile(int? bookID) {
    return File('${appDocumentsDirectory.path}/$bookID.jpg');
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}
