import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/backup/csv_import_goodreads.dart';
import 'package:openreads/model/book.dart';

Future<List<Book>> _parseFixture(WidgetTester tester, String name) async {
  await tester.pumpWidget(const SizedBox());

  return CSVImportGoodreads.parseCSV(
    tester.element(find.byType(SizedBox)),
    File('test/fixtures/$name').readAsBytesSync(),
  );
}

void main() {
  group('Goodreads export from 2026', () {
    testWidgets('parses every row', (tester) async {
      final books = await _parseFixture(tester, 'goodreads_2026.csv');

      expect(books.map((e) => e.title),
          ['Dune (Dune, #1)', 'Good Omens', 'Project Hail Mary']);
      expect(books.map((e) => e.status),
          [BookStatus.read, BookStatus.read, BookStatus.forLater]);
      expect(books.map((e) => e.rating), [45, 50, null]);
    });

    testWidgets('cleans HTML from reviews', (tester) async {
      final books = await _parseFixture(tester, 'goodreads_2026.csv');

      expect(books[0].myReview,
          'Read it twice.\n\nFear is the mind-killer.\nStill great!');
      expect(books[1].myReview, 'Crowley & Aziraphale <3');
      expect(books[2].myReview, null);
    });
  });
}
