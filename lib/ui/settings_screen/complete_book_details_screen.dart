import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_lookup_result.dart';
import 'package:openreads/model/ol_search_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/settings_screen/widgets/widgets.dart';

class CompleteBookDetailsScreen extends StatefulWidget {
  const CompleteBookDetailsScreen({
    super.key,
    this.bookIDs,
  });

  final List<int>? bookIDs;

  // books without a work ID or a first published year that can be looked up
  static bool canBeCompleted(Book book) {
    if (book.deleted) return false;
    if (book.olWorkId != null && book.originalPublicationYear != null) {
      return false;
    }

    return _getQuery(book) != null;
  }

  static String? _getQuery(Book book) {
    if (book.olEditionId != null) return 'edition_key:${book.olEditionId}';

    final isbn = book.isbn?.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (isbn != null && isbn.isNotEmpty) return 'isbn:$isbn';

    if (book.olWorkId != null) return 'key:/works/${book.olWorkId}';

    return null;
  }

  @override
  State<CompleteBookDetailsScreen> createState() =>
      _CompleteBookDetailsScreenState();
}

class _CompleteBookDetailsScreenState extends State<CompleteBookDetailsScreen> {
  // probably offline when that many fail in a row
  static const _maxFailedInRow = 3;

  bool _isStarted = false;
  bool _isLookingUp = false;
  int _totalBooks = 0;
  int _checkedBooks = 0;

  final _updatedBooks = <Book>[];
  final _notFoundBooks = <int, OLLookupResult>{};

  Future<void> _startLookup() async {
    setState(() {
      _isStarted = true;
      _isLookingUp = true;
    });

    final allBooks = widget.bookIDs == null
        ? await bookCubit.allBooks.first
        : await bookCubit.getBooksByIDs(widget.bookIDs!);
    if (!mounted) return;

    await _lookUpBooks(
      allBooks.where(CompleteBookDetailsScreen.canBeCompleted).toList(),
    );
  }

  Future<void> _tryAgainAll() async {
    final failedBooks = _notFoundBooks.values
        .where(_canTryAgain)
        .map((notFound) => notFound.book)
        .toList();

    setState(() {
      for (final book in failedBooks) {
        _notFoundBooks[book.id!] = _notFoundBooks[book.id]!.copyWith(
          isLoading: true,
        );
      }
    });

    await _lookUpBooks(failedBooks);
  }

  Future<void> _tryAgain(OLLookupResult notFound) async {
    setState(() {
      _notFoundBooks[notFound.book.id!] = notFound.copyWith(isLoading: true);
    });

    await _lookUpBook(notFound.book);
  }

  bool _canTryAgain(OLLookupResult notFound) {
    return notFound.reason == OLLookupProblem.downloadFailed &&
        !notFound.isLoading;
  }

  Future<void> _lookUpBooks(List<Book> books) async {
    var failedInRow = 0;

    setState(() {
      _isLookingUp = true;
      _totalBooks = books.length;
      _checkedBooks = 0;
    });

    for (final book in books) {
      if (failedInRow < _maxFailedInRow) {
        final reason = await _lookUpBook(book);
        if (!mounted) return;

        failedInRow =
            reason == OLLookupProblem.downloadFailed ? failedInRow + 1 : 0;
      } else {
        _setNotFound(book, OLLookupProblem.downloadFailed);
      }

      setState(() {
        _checkedBooks++;
      });
    }

    setState(() {
      _isLookingUp = false;
    });
  }

  Future<OLSearchResultDoc?> _getWork(String query) async {
    final (work, _) = await (
      OpenLibraryService().getWorkByQuery(query),
      // Open Library allows 1 request per second
      Future.delayed(const Duration(seconds: 1)),
    ).wait;

    return work;
  }

  Future<OLLookupProblem?> _lookUpBook(Book book) async {
    var query = CompleteBookDetailsScreen._getQuery(book);
    if (query == null) return null;

    OLSearchResultDoc? work;
    var isWorkFallback = false;

    try {
      work = await _getWork(query);

      // the edition or ISBN can be missing in Open Library, the work not
      final workQuery = 'key:/works/${book.olWorkId}';
      if (work == null && book.olWorkId != null && query != workQuery) {
        query = workQuery;
        isWorkFallback = true;
        work = await _getWork(query);
      }
    } catch (error) {
      if (mounted) _setNotFound(book, OLLookupProblem.downloadFailed);
      return OLLookupProblem.downloadFailed;
    }

    if (!mounted) return null;

    if (work == null) {
      _setNotFound(book, OLLookupProblem.bookNotFound);
      return OLLookupProblem.bookNotFound;
    }

    // the book could be edited or deleted in the meantime
    final currentBook = await bookCubit.getBook(book.id!);
    if (!mounted) return null;

    if (currentBook == null || currentBook.deleted) {
      setState(() {
        _notFoundBooks.remove(book.id);
      });
      return null;
    }

    final completedBook = _getCompletedBook(
      currentBook,
      work,
      isWorkOnly: query.startsWith('key:'),
      // the book's own edition is unknown, its year can be right
      canFixEditionYear: !isWorkFallback,
    );

    if (completedBook != null) {
      await bookCubit.updateBook(completedBook);
      if (!mounted) return null;

      _updateOpenBook(completedBook);
    }

    setState(() {
      _notFoundBooks.remove(book.id);

      if (completedBook != null) {
        _updatedBooks.removeWhere((e) => e.id == book.id);
        _updatedBooks.add(completedBook);
      }
    });

    return null;
  }

  // fills only empty fields, except the edition year when it is
  // the first publish year saved by older versions of the app
  Book? _getCompletedBook(
    Book book,
    OLSearchResultDoc work, {
    required bool isWorkOnly,
    required bool canFixEditionYear,
  }) {
    final completedBook = book.copyWith();
    final firstPublishYear = work.firstPublishYear;
    final editionYear =
        isWorkOnly ? null : int.tryParse(work.edition?.year ?? '');

    completedBook.olWorkId ??= Book.parseOLWorkId(work.key);
    completedBook.originalPublicationYear ??= firstPublishYear;

    if (!isWorkOnly) {
      completedBook.olEditionId ??= Book.parseOLEditionId(work.edition?.key);
      completedBook.language ??= work.edition?.languageCode;
    }

    // an edition without a year can't tell which year was saved
    final isEditionYearFixed = canFixEditionYear &&
        book.publicationYear != null &&
        book.publicationYear == firstPublishYear &&
        book.publicationYear != editionYear &&
        (isWorkOnly || editionYear != null);

    if (isEditionYearFixed) completedBook.publicationYear = editionYear;
    completedBook.publicationYear ??= editionYear;

    final isChanged = completedBook.olWorkId != book.olWorkId ||
        completedBook.olEditionId != book.olEditionId ||
        completedBook.language != book.language ||
        completedBook.originalPublicationYear != book.originalPublicationYear ||
        completedBook.publicationYear != book.publicationYear;

    if (!isChanged) return null;

    completedBook.dateModified = DateTime.now();

    return completedBook;
  }

  // the book can be open when its details arrive
  void _updateOpenBook(Book book) {
    if (context.read<CurrentBookCubit>().state.id == book.id) {
      context.read<CurrentBookCubit>().setBook(book);
    }
  }

  void _setNotFound(Book book, OLLookupProblem reason) {
    setState(() {
      _notFoundBooks[book.id!] = OLLookupResult(book: book, reason: reason);
    });
  }

  @override
  void initState() {
    super.initState();

    // imported books are looked up right away
    if (widget.bookIDs != null) {
      _startLookup();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OLLookupView(
      title: LocaleKeys.complete_book_details.tr(),
      explanation: LocaleKeys.complete_book_details_explanation.tr(),
      updatedTitle: LocaleKeys.updated_books.tr(),
      problemsTitle: LocaleKeys.no_search_results.tr(),
      isStarted: _isStarted,
      isRunning: _isLookingUp,
      progress: _totalBooks == 0 ? 0 : _checkedBooks / _totalBooks,
      checkedBooks: _checkedBooks,
      totalBooks: _totalBooks,
      updatedBooks: _updatedBooks,
      problems: _notFoundBooks.values.toList(),
      canTryAgain: !_isLookingUp && _notFoundBooks.values.any(_canTryAgain),
      onStartPressed: _startLookup,
      onTryAgainAllPressed: _tryAgainAll,
      onTryAgainPressed: _tryAgain,
      captionBuilder: (book) => book.originalPublicationYear?.toString(),
    );
  }
}
