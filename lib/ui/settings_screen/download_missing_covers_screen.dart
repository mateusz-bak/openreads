import 'dart:collection';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/home_screen/home_screen.dart';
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

  bool _isDownloading = false;
  String _progress = '';
  int _progressValue = 0;
  List<Book> downloadedCovers = [];

  _startCoverDownload() async {
    setState(() {
      _isDownloading = true;
      _progressValue = 0;
    });

    final books = await bookCubit.allBooks.first;
    await _downloadCovers(books);

    if (!mounted) return;

    setState(() {
      _isDownloading = false;
    });
  }

  _startCoverDownloadForImportedBooks(BuildContext context) async {
    setState(() {
      _isDownloading = true;
      _progressValue = 0;
    });

    final books = await _getListOfBooksFromListOfIDs(widget.bookIDs!);
    await _downloadCovers(books);

    if (!context.mounted) return;

    setState(() {
      _isDownloading = false;
    });

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const HomeScreen(),
      ),
      (route) => false,
    );
  }

  Future<List<Book>> _getListOfBooksFromListOfIDs(List<int> bookIDs) async {
    final listOfBooks = List<Book>.empty(growable: true);

    for (final bookID in widget.bookIDs!) {
      final book = await bookCubit.getBook(bookID);

      if (book != null) {
        listOfBooks.add(book);
      }
    }

    return listOfBooks;
  }

  Future<void> _downloadCovers(List<Book> allBooks) async {
    if (!mounted) return;

    final books = allBooks
        .where((book) => !book.hasCover && (book.isbn?.isNotEmpty ?? false))
        .toList();
    final queue = Queue<(Book, String)>();
    final downloads = <Future<void>>[];
    var activeDownloads = 0;
    var allDownloaded = true;
    var failedLookups = 0;
    var failedInRow = 0;

    _addProgress(0, books.length);

    // some covers take up to 30 seconds, the others don't wait for them
    Future<void> downloadNextCovers() async {
      activeDownloads++;

      // probably offline when that many fail in a row
      while (queue.isNotEmpty && failedInRow < _parallelDownloads) {
        final (book, url) = queue.removeFirst();
        final isDownloaded = await _downloadCover(book, url);

        if (!mounted) return;

        if (isDownloaded) {
          failedInRow = 0;
        } else {
          failedInRow++;
          allDownloaded = false;
        }

        _addProgress(1, books.length);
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
        allDownloaded = false;
        failedLookups++;
        // probably offline
        if (failedLookups == 2) break;

        _addProgress(batch.length, books.length);
        continue;
      }

      failedLookups = 0;

      for (final book in batch) {
        final url = coverUrls[book.isbn];

        if (url != null) {
          queue.add((book, url));
        } else {
          _addProgress(1, books.length);
        }
      }

      // covers download while the next books are looked up
      final freeDownloads = _parallelDownloads - activeDownloads;
      for (var j = 0; j < freeDownloads; j++) {
        downloads.add(downloadNextCovers());
      }
    }

    await Future.wait(downloads);

    if (mounted && !allDownloaded) {
      errorSnackBar(LocaleKeys.cover_search_error.tr());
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

  void _addProgress(int value, int total) {
    setState(() {
      _progressValue += value;
      _progress = '$_progressValue/$total';
    });
  }

  Future<bool> _downloadCover(Book book, String url) async {
    try {
      final isDownloaded = await bookCubit.downloadCover(book, url);

      if (isDownloaded && mounted) {
        setState(() {
          downloadedCovers.add(book);
        });
      }

      return isDownloaded;
    } catch (error) {
      return false;
    }
  }

  @override
  initState() {
    super.initState();

    // If bookIDs is not null, then we are downloading covers automatically
    // for imported books
    if (widget.bookIDs != null) {
      _startCoverDownloadForImportedBooks(context);
    }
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
          _isDownloading
              ? const LinearProgressIndicator(minHeight: 4)
              : const SizedBox(height: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 10, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    LocaleKeys.download_missing_covers_explanation.tr(),
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      widget.bookIDs == null
                          ? _buildStartButton(context)
                          : const SizedBox(),
                      const SizedBox(width: 20),
                      Text(
                        _progress,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _progress != ''
                      ? Text(
                          '${LocaleKeys.downloaded_covers.tr()} (${downloadedCovers.length})',
                          style: const TextStyle(fontSize: 16),
                        )
                      : const SizedBox(),
                  const SizedBox(height: 10),
                  _buildGridOfCovers(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ElevatedButton _buildStartButton(BuildContext context) {
    return ElevatedButton(
      onPressed: _isDownloading ? null : _startCoverDownload,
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

  Expanded _buildGridOfCovers() {
    return Expanded(
      child: Scrollbar(
        child: GridView.builder(
          itemCount: downloadedCovers.length,
          itemBuilder: (BuildContext context, int index) {
            final book = downloadedCovers[downloadedCovers.length - index - 1];
            final coverFile = book.getCoverFile();

            return MissingCoverView(coverFile: coverFile);
          },
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 5,
            mainAxisSpacing: 5,
            childAspectRatio: 1 / 1.5,
          ),
        ),
      ),
    );
  }
}
