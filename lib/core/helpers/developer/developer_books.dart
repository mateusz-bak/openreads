import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/helpers/developer/book_generator.dart';
import 'package:openreads/core/helpers/developer/cover_generator.dart';
import 'package:openreads/core/helpers/developer/demo_books.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/resources/open_library_service.dart';

class DeveloperBooks {
  static Future<int> addBooks(List<Book> books, int coverPercent) async {
    final random = Random();
    final pool = coverPercent > 0 ? await CoverGenerator.getPool() : null;
    final covers = List<Uint8List?>.empty(growable: true);

    for (final book in books) {
      if (pool == null || random.nextInt(100) >= coverPercent) {
        covers.add(null);
        continue;
      }

      final cover = pool[random.nextInt(pool.length)];
      book.hasCover = true;
      book.blurHash = cover.blurHash;
      covers.add(cover.bytes);
    }

    return _insertBooks(books, covers);
  }

  // demo books get real covers from Open Library
  static Future<int> addDemoBooks(List<Book> books) async {
    final covers = await Future.wait(books.map(_downloadCover));

    return _insertBooks(books, covers);
  }

  static Future<Uint8List?> _downloadCover(Book book) async {
    final cover = await OpenLibraryService().getCover(book.isbn!);
    if (cover == null) return null;

    book.hasCover = true;
    book.blurHash = await createBlurHash(cover);

    return cover;
  }

  static Future<int> _insertBooks(
    List<Book> books,
    List<Uint8List?> covers,
  ) async {
    final bookIDs = await bookCubit.insertBooks(books);

    // saved before the slow cover writes, so removal works even if they fail
    await _saveGeneratedBookIDs({...await _getGeneratedBookIDs(), ...bookIDs});

    try {
      await bookCubit.saveCovers({
        for (var i = 0; i < bookIDs.length; i++)
          if (covers[i] != null) bookIDs[i]: covers[i]!,
      });
    } finally {
      await bookCubit.refreshAllBooks();
    }

    return bookIDs.length;
  }

  static Future<int> removeGeneratedBooks() async {
    final books = await getGeneratedBooks();
    final bookIDs = books.map((book) => book.id!).toSet();

    await bookCubit.deleteBooks(bookIDs);
    await _saveGeneratedBookIDs({});
    clearMemoryImageCache();

    return bookIDs.length;
  }

  static Future<int> removeAllBooks() async {
    final count = await bookCubit.removeAllBooks();
    await bookCubit.getDeletedBooks();

    for (final file in coverFiles()) {
      await file.delete();
    }
    await _saveGeneratedBookIDs({});

    // a backup restored next brings back the same IDs and cover file names
    clearMemoryImageCache();

    return count;
  }

  // generated book had ID saved during generation && has the tag or is a demo book
  static Future<List<Book>> getGeneratedBooks() async {
    final books = await bookCubit.getAllBooksIncludingDeleted();
    final generatedBookIDs = await _getGeneratedBookIDs();
    final demoIsbns = await DemoBooks.getIsbns();

    return books
        .where((book) =>
            generatedBookIDs.contains(book.id) &&
            (book.tags?.split('|||||').contains(BookGenerator.generatedTag) ==
                    true ||
                demoIsbns.contains(book.isbn)))
        .toList();
  }

  static Future<int> countAllBooks() async {
    final books = await bookCubit.getAllBooksIncludingDeleted();
    return books.length;
  }

  static List<File> coverFiles() {
    final coverName = RegExp(r'^\d+\.jpg$');

    return appDocumentsDirectory
        .listSync()
        .whereType<File>()
        .where((file) => coverName.hasMatch(file.uri.pathSegments.last))
        .toList();
  }

  static void clearMemoryImageCache() {
    imageCache.clear();
    imageCache.clearLiveImages();
  }

  static Future<Set<int>> _getGeneratedBookIDs() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bookIDs = prefs.getStringList(
      SharedPreferencesKeys.developerGeneratedBooks,
    );

    return (bookIDs ?? []).map(int.tryParse).whereType<int>().toSet();
  }

  static Future<void> _saveGeneratedBookIDs(Set<int> bookIDs) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      SharedPreferencesKeys.developerGeneratedBooks,
      bookIDs.map((bookID) => '$bookID').toList(),
    );
  }
}
