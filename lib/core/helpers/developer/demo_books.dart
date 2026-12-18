import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';

// a realistic library for store screenshots
class DemoBooks {
  static const challengeBooks = 36;
  static const challengePages = 12000;

  static const _path = 'assets/developer/demo_books.json';

  // reading speed in pages per day, cycled so reading times differ
  static const _paces = [18, 25, 35];

  static Future<Set<String>> getIsbns() async {
    final groups = (await _load())['books'] as Map<String, dynamic>;

    return {
      for (final books in groups.values)
        for (final book in books) book['isbn'] as String,
    };
  }

  static Future<List<Book>> generate() async {
    final json = await _load();
    final groups = json['books'] as Map<String, dynamic>;
    final sentences = _splitSentences(json['loremIpsum']);

    return [
      ..._withFinishedThisYear(
        _parseBooks(groups['finishedThisYear'], BookStatus.read, sentences),
      ),
      ..._withFinishedLastYear(
        _parseBooks(groups['finishedLastYear'], BookStatus.read, sentences),
      ),
      ..._withStartedDaysAgo(
        _parseBooks(groups['inProgress'], BookStatus.inProgress, sentences),
        3,
      ),
      ..._withStartedDaysAgo(
        _parseBooks(groups['unfinished'], BookStatus.unfinished, sentences),
        150,
      ),
      ..._withAddedDaysAgo(
        _parseBooks(groups['forLater'], BookStatus.forLater, sentences),
      ),
    ];
  }

  static Future<Map<String, dynamic>> _load() async {
    return jsonDecode(await rootBundle.loadString(_path));
  }

  static List<String> _splitSentences(List<dynamic> paragraphs) {
    return [
      for (final paragraph in paragraphs)
        ...(paragraph as String).split(RegExp(r'(?<=[.?])\s+')),
    ];
  }

  static String? _loremIpsum(List<String> sentences, int start, int? count) {
    if (count == null) return null;

    final paragraphs = <String>[];

    for (var i = 0; i < count; i += 3) {
      paragraphs.add([
        for (var j = i; j < min(i + 3, count); j++)
          sentences[(start + j) % sentences.length],
      ].join(' '));
    }

    return paragraphs.join('\n\n');
  }

  static List<Book> _parseBooks(
    List<dynamic> books,
    BookStatus status,
    List<String> sentences,
  ) {
    return books.map((book) => _parseBook(book, status, sentences)).toList();
  }

  static Book _parseBook(
    Map<String, dynamic> json,
    BookStatus status,
    List<String> sentences,
  ) {
    final rating = json['rating'] as num?;
    final rereadYearsAgo = json['rereadYearsAgo'] as int?;
    final start = (json['title'] as String).length;

    return Book(
      title: json['title'],
      subtitle: json['subtitle'],
      author: json['author'],
      isbn: json['isbn'],
      olEditionId: json['olEditionId'],
      status: status,
      pages: json['pages'],
      publicationYear: json['publicationYear'],
      bookFormat: _parseFormat(json['format']),
      rating: (rating != null) ? (rating * 10).round() : null,
      tags: (json['tags'] as List<dynamic>).join('|||||'),
      favourite: json['favourite'] ?? false,
      description: _loremIpsum(sentences, start, json['descriptionSentences']),
      myReview: _loremIpsum(sentences, start + 4, json['reviewSentences']),
      notes: _loremIpsum(sentences, start + 8, json['notesSentences']),
      // the earlier reading of a re-read, the newest one is added later
      readings: (rereadYearsAgo != null)
          ? [
              Reading(
                startDate: DateTime(_today.year - rereadYearsAgo, 8, 1),
                finishDate: DateTime(_today.year - rereadYearsAgo, 8, 14),
              ),
            ]
          : [],
      dateAdded: DateTime.now(),
      dateModified: DateTime.now(),
    );
  }

  static BookFormat _parseFormat(String? format) {
    switch (format) {
      case 'hardcover':
        return BookFormat.hardcover;
      case 'ebook':
        return BookFormat.ebook;
      case 'audiobook':
        return BookFormat.audiobook;
      default:
        return BookFormat.paperback;
    }
  }

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  // finish dates spread evenly from January 1st
  static List<Book> _withFinishedThisYear(List<Book> books) {
    final today = _today;

    // utc avoids DST shifts
    final pastDays = DateTime.utc(today.year, today.month, today.day)
        .difference(DateTime.utc(today.year, 1, 1))
        .inDays;

    for (var i = 0; i < books.length; i++) {
      final finishDate = DateTime(
        today.year,
        1,
        1 + (pastDays * (i + 1) / (books.length + 1)).round(),
      );

      _addReading(books[i], finishDate, _paces[i % _paces.length]);
    }

    return books;
  }

  static List<Book> _withFinishedLastYear(List<Book> books) {
    final year = _today.year - 1;

    for (var i = 0; i < books.length; i++) {
      final finishDate = DateTime(
        year,
        1,
        1 + (365 * (i + 1) / (books.length + 1)).round(),
      );

      _addReading(books[i], finishDate, _paces[i % _paces.length]);
    }

    return books;
  }

  static List<Book> _withStartedDaysAgo(List<Book> books, int days) {
    for (var i = 0; i < books.length; i++) {
      final startDate = _today.subtract(Duration(days: days + i * 18));

      books[i].readings = [Reading(startDate: startDate)];
      books[i].dateAdded = startDate.subtract(const Duration(days: 7));
    }

    return books;
  }

  static List<Book> _withAddedDaysAgo(List<Book> books) {
    for (var i = 0; i < books.length; i++) {
      books[i].dateAdded = _today.subtract(Duration(days: 10 + i * 20));
    }

    return books;
  }

  // newest reading is first
  static void _addReading(Book book, DateTime finishDate, int pace) {
    final days = ((book.pages ?? 300) / pace).ceil();
    final startDate = finishDate.subtract(Duration(days: days));

    book.readings = [
      Reading(startDate: startDate, finishDate: finishDate),
      ...book.readings,
    ];

    final firstStartDate = book.readings.last.startDate ?? startDate;
    book.dateAdded = firstStartDate.subtract(const Duration(days: 7));
  }
}
