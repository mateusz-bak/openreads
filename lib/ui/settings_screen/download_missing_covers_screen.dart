import 'dart:async';
import 'dart:collection';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/missing_cover.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/add_book_screen/add_book_screen.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/settings_screen/widgets/widgets.dart';

class DownloadMissingCoversScreen extends StatefulWidget {
  const DownloadMissingCoversScreen({
    super.key,
    this.bookIDs,
  });

  final List<int>? bookIDs;

  @override
  State<DownloadMissingCoversScreen> createState() =>
      _DownloadMissingCoversScreenState();
}

class _DownloadMissingCoversScreenState
    extends State<DownloadMissingCoversScreen> {
  static const _lookupSize = 50;
  static const _parallelDownloads = 10;

  bool _isStarted = false;
  bool _isDownloading = false;
  int _totalBooks = 0;
  int _checkedBooks = 0;
  int _unlistedBooks = 0;
  StreamSubscription<List<Book>>? _booksSubscription;

  final _downloadedBooks = <Book>[];
  final _missingCovers = <int, MissingCover>{};

  bool _hasIsbn(Book book) => book.isbn?.trim().isNotEmpty ?? false;

  Future<void> _startCoverDownload() async {
    setState(() {
      _isStarted = true;
      _isDownloading = true;
    });

    final allBooks = widget.bookIDs == null
        ? await bookCubit.allBooks.first
        : await _getListOfBooksFromListOfIDs(widget.bookIDs!);
    if (!mounted) return;

    final books = allBooks.where((book) => !book.hasCover).toList();

    setState(() {
      _unlistedBooks = books.where(_hasIsbn).length;

      for (final book in books.where((book) => !_hasIsbn(book))) {
        _setMissingCover(book, MissingCoverReason.noIsbn);
      }
    });

    _booksSubscription = bookCubit.allBooks.listen(_onBooksChanged);

    await _downloadCovers(books.where(_hasIsbn).toList());
  }

  Future<void> _tryAgainAll() async {
    final failedCovers = _missingCovers.values.where(_canTryAgain).toList();

    setState(() {
      for (final cover in failedCovers) {
        _missingCovers[cover.book.id!] = cover.copyWith(isLoading: true);
      }
    });

    await _downloadCovers(failedCovers.map((cover) => cover.book).toList());
  }

  bool _canTryAgain(MissingCover cover) {
    return cover.reason == MissingCoverReason.downloadFailed &&
        !cover.isLoading;
  }

  Future<List<Book>> _getListOfBooksFromListOfIDs(List<int> bookIDs) async {
    final listOfBooks = List<Book>.empty(growable: true);

    for (final bookID in bookIDs) {
      final book = await bookCubit.getBook(bookID);

      if (book != null && !book.deleted) {
        listOfBooks.add(book);
      }
    }

    return listOfBooks;
  }

  Future<void> _downloadCovers(List<Book> books) async {
    final uncheckedBooks = {for (final book in books) book.id!: book};
    final listedIDs = _missingCovers.keys.toSet();
    final queue = Queue<(Book, String)>();
    final downloads = <Future<void>>[];
    var activeDownloads = 0;
    var failedLookups = 0;
    var failedInRow = 0;

    setState(() {
      _isDownloading = true;
      _totalBooks = books.length;
      _checkedBooks = 0;
    });

    Future<void> onBookChecked(
      Book book,
      MissingCoverReason? reason, {
      String? url,
    }) async {
      uncheckedBooks.remove(book.id);

      await _saveResult(book, reason, coverUrl: url);
      if (!mounted) return;

      setState(() {
        _checkedBooks++;
        if (!listedIDs.contains(book.id)) _unlistedBooks--;
      });
    }

    // some covers take up to 30 seconds, the others don't wait for them
    Future<void> downloadNextCovers() async {
      activeDownloads++;

      // probably offline when that many fail in a row
      while (queue.isNotEmpty && failedInRow < _parallelDownloads) {
        final (book, url) = queue.removeFirst();
        final reason = await _downloadCover(book, url);

        if (!mounted) return;

        failedInRow =
            reason == MissingCoverReason.downloadFailed ? failedInRow + 1 : 0;

        await onBookChecked(book, reason, url: url);
        if (!mounted) return;
      }

      activeDownloads--;
    }

    for (var i = 0; i < books.length; i += _lookupSize) {
      if (failedInRow >= _parallelDownloads) break;

      final batch = books.skip(i).take(_lookupSize).toList();
      final coverUrls =
          await _getCoverUrls(batch) ?? await _getCoverUrls(batch);

      if (!mounted) return;

      if (coverUrls == null) {
        failedLookups++;
        // probably offline
        if (failedLookups == 2) break;

        continue;
      }

      failedLookups = 0;

      for (final book in batch) {
        final url = coverUrls[book.isbn];
        if (url != null) queue.add((book, url));
      }

      // covers download while the next books are looked up
      final freeDownloads = _parallelDownloads - activeDownloads;
      for (var j = 0; j < freeDownloads; j++) {
        downloads.add(downloadNextCovers());
      }

      for (final book in batch) {
        if (coverUrls[book.isbn] != null) continue;

        await onBookChecked(book, MissingCoverReason.notFound);
        if (!mounted) return;
      }
    }

    await Future.wait(downloads);
    if (!mounted) return;

    for (final book in uncheckedBooks.values.toList()) {
      await onBookChecked(book, MissingCoverReason.downloadFailed);
      if (!mounted) return;
    }

    setState(() {
      _isDownloading = false;
    });
  }

  Future<void> _tryAgain(MissingCover missingCover) async {
    final book = missingCover.book;
    var url = missingCover.coverUrl;
    MissingCoverReason? reason = MissingCoverReason.downloadFailed;

    setState(() {
      _missingCovers[book.id!] = missingCover.copyWith(isLoading: true);
    });

    if (url == null) {
      final coverUrls = await _getCoverUrls([book]);
      url = coverUrls?[book.isbn];

      if (coverUrls != null && url == null) {
        reason = MissingCoverReason.notFound;
      }
    }

    if (url != null) reason = await _downloadCover(book, url);

    await _saveResult(book, reason, coverUrl: url);
  }

  Future<void> _saveResult(
    Book book,
    MissingCoverReason? reason, {
    String? coverUrl,
  }) async {
    // the book could be edited or deleted in the meantime
    final currentBook = await bookCubit.getBook(book.id!);
    if (!mounted) return;

    setState(() {
      if (currentBook == null || currentBook.deleted) {
        _missingCovers.remove(book.id);
      } else if (currentBook.hasCover) {
        _setDownloadedCover(currentBook);
      } else {
        _setMissingCover(
          currentBook,
          reason ?? MissingCoverReason.removed,
          coverUrl: coverUrl,
        );
      }
    });

    final missingCover = _missingCovers[book.id];

    if (missingCover != null && missingCover.book.isbn != book.isbn) {
      _onIsbnChanged(missingCover.book);
    }
  }

  void _onIsbnChanged(Book book) {
    if (_hasIsbn(book)) {
      _tryAgain(
        MissingCover(book: book, reason: MissingCoverReason.downloadFailed),
      );
    } else {
      setState(() {
        _setMissingCover(book, MissingCoverReason.noIsbn);
      });
    }
  }

  Future<Map<String, String>?> _getCoverUrls(List<Book> books) async {
    if (!mounted) return null;

    try {
      final (coverUrls, _) = await (
        OpenLibraryService().getCoverUrls(
          books.map((book) => book.isbn!).toList(),
        ),
        // Open Library allows 1 request per second
        Future.delayed(const Duration(seconds: 1)),
      ).wait;

      return coverUrls;
    } catch (error) {
      return null;
    }
  }

  Future<MissingCoverReason?> _downloadCover(Book book, String url) async {
    try {
      final isDownloaded = await bookCubit.downloadCover(book, url);
      if (!isDownloaded) return MissingCoverReason.notFound;

      final currentBook = await bookCubit.getBook(book.id!);
      if (currentBook != null && mounted) _updateOpenBook(currentBook);

      return null;
    } catch (error) {
      return MissingCoverReason.downloadFailed;
    }
  }

  // the book can be open or edited when its cover arrives
  void _updateOpenBook(Book book) {
    if (context.read<CurrentBookCubit>().state.id == book.id) {
      context.read<CurrentBookCubit>().setBook(book);
    }

    final editedBook = context.read<EditBookCubit>().state;

    if (editedBook.id == book.id &&
        editedBook.isbn == book.isbn &&
        !editedBook.hasCover) {
      context.read<EditBookCoverCubit>().setCover(book.getCoverBytes());
      context.read<EditBookCubit>().setBlurHash(book.blurHash);
      context.read<EditBookCubit>().setHasCover(true);
    }
  }

  void _setDownloadedCover(Book book) {
    _missingCovers.remove(book.id);

    if (_downloadedBooks.every((e) => e.id != book.id)) {
      _downloadedBooks.add(book);
    }
  }

  void _setMissingCover(
    Book book,
    MissingCoverReason reason, {
    String? coverUrl,
  }) {
    _missingCovers[book.id!] = MissingCover(
      book: book,
      reason: reason,
      coverUrl: coverUrl,
    );
  }

  // books can be edited or deleted from this screen
  void _onBooksChanged(List<Book> books) {
    final booksByID = {for (final book in books) book.id: book};
    final booksWithNewIsbn = <Book>[];

    setState(() {
      _downloadedBooks.removeWhere((book) => !booksByID.containsKey(book.id));

      for (var i = 0; i < _downloadedBooks.length; i++) {
        final book = booksByID[_downloadedBooks[i].id]!;
        if (book.hasCover) _downloadedBooks[i] = book;
      }

      for (final cover in _missingCovers.values.toList()) {
        final book = booksByID[cover.book.id];

        if (book == null) {
          _missingCovers.remove(cover.book.id);
        } else if (book.hasCover) {
          _setDownloadedCover(book);
        } else if (cover.isLoading || book.isbn == cover.book.isbn) {
          _missingCovers[book.id!] = cover.copyWith(book: book);
        } else {
          booksWithNewIsbn.add(book);
        }
      }
    });

    booksWithNewIsbn.forEach(_onIsbnChanged);

    for (final book in _downloadedBooks.toList()) {
      if (!booksByID[book.id]!.hasCover) _checkRemovedCover(book);
    }
  }

  Future<void> _checkRemovedCover(Book book) async {
    // the list could be loaded just before the cover was saved
    final currentBook = await bookCubit.getBook(book.id!);
    if (currentBook == null || currentBook.hasCover || !mounted) return;

    setState(() {
      _downloadedBooks.removeWhere((e) => e.id == book.id);
      _setMissingCover(currentBook, MissingCoverReason.removed);
    });

    if (currentBook.isbn != book.isbn) _onIsbnChanged(currentBook);
  }

  Future<void> _openBook(Book book, String heroTag) async {
    final currentBook = await bookCubit.getBook(book.id!);
    if (currentBook == null || !mounted) return;

    context.read<CurrentBookCubit>().setBook(currentBook);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookScreen(heroTag: heroTag),
      ),
    );
  }

  Future<void> _editBook(Book book) async {
    final currentBook = await bookCubit.getBook(book.id!);
    if (currentBook == null || !mounted) return;

    context.read<EditBookCubit>().setBook(currentBook);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AddBookScreen(editingExistingBook: true),
      ),
    );
  }

  @override
  void initState() {
    super.initState();

    // If bookIDs is not null, then we are downloading covers automatically
    // for imported books
    if (widget.bookIDs != null) {
      _startCoverDownload();
    }
  }

  @override
  void dispose() {
    _booksSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          LocaleKeys.download_missing_covers.tr(),
          style: const TextStyle(fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          _isDownloading ? _buildProgressBar() : const SizedBox(height: 4),
          Expanded(
            child: Scrollbar(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _isStarted
                        ? _buildDownloadedCovers()
                        : _buildExplanation(),
                  ),
                  if (_missingCovers.isNotEmpty)
                    SliverToBoxAdapter(child: _buildMissingCoversHeader()),
                  MissingCoversList(
                    key: const ValueKey('missing_covers'),
                    missingCovers: _missingCovers.values.toList(),
                    onBookPressed: (book) =>
                        _openBook(book, 'missing_cover_${book.id}'),
                    onEditPressed: _editBook,
                    onTryAgainPressed: _tryAgain,
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: 0,
        end: _totalBooks == 0 ? 0 : _checkedBooks / _totalBooks,
      ),
      duration: context.motion(AppMotion.medium),
      curve: AppMotion.standard,
      builder: (context, value, _) => LinearProgressIndicator(
        minHeight: 4,
        // nothing is checked until the first lookup ends
        value: value == 0 ? null : value,
      ),
    );
  }

  Widget _buildExplanation() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LocaleKeys.download_missing_covers_explanation.tr(),
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          _buildStartButton(),
        ],
      ),
    );
  }

  ElevatedButton _buildStartButton() {
    return ElevatedButton(
      onPressed: _startCoverDownload,
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.secondary,
        foregroundColor: Theme.of(context).colorScheme.onSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
      ),
      child: Text(LocaleKeys.start_button.tr()),
    );
  }

  Widget _buildDownloadedCovers() {
    final listedBooks = _downloadedBooks.length + _missingCovers.length;
    final loadingBooks =
        _missingCovers.values.where((cover) => cover.isLoading).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${LocaleKeys.downloaded_covers.tr()} (${_downloadedBooks.length})',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(width: 20),
              Text(
                '${listedBooks - loadingBooks}/${listedBooks + _unlistedBooks}',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
        if (_isDownloading || _downloadedBooks.isNotEmpty)
          DownloadedCoversRow(
            books: _downloadedBooks,
            onBookPressed: _openBook,
          ),
      ],
    );
  }

  Widget _buildMissingCoversHeader() {
    final canTryAgain =
        !_isDownloading && _missingCovers.values.any(_canTryAgain);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${LocaleKeys.no_cover.tr()} (${_missingCovers.length})',
                style: const TextStyle(fontSize: 16),
              ),
            ),
            if (canTryAgain)
              TextButton(
                onPressed: _tryAgainAll,
                child: Text(LocaleKeys.try_again.tr()),
              ),
          ],
        ),
      ),
    );
  }
}
