import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/main.dart';
import 'package:openreads/logic/cubit/default_book_status_cubit.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/logic/cubit/default_book_tags_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/add_book_screen/add_book_screen.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/keyboard_dismissable.dart';
import 'package:openreads/ui/common/quick_add_sheet.dart';
import 'package:openreads/ui/search_ol_editions_screen/widgets/widgets.dart';

class SearchOLEditionsScreen extends StatefulWidget {
  const SearchOLEditionsScreen({
    super.key,
    required this.editionsCount,
    required this.title,
    this.subtitle,
    required this.author,
    required this.pagesMedian,
    required this.isbn,
    required this.olid,
    required this.firstPublishYear,
    required this.status,
  });

  final int editionsCount;
  final String title;
  final String? subtitle;
  final String author;
  final int? pagesMedian;
  final List<String>? isbn;
  final String olid;
  final int? firstPublishYear;
  final BookStatus status;

  @override
  State<SearchOLEditionsScreen> createState() => _SearchOLEditionsScreenState();
}

class _SearchOLEditionsScreenState extends State<SearchOLEditionsScreen> {
  // the most Open Library allows, almost every book fits in one page
  static const _pageSize = 1000;

  // smaller books show all editions at once, without language rows
  static const _maxEditionsWithoutRows = 12;

  static const String coverBaseUrl = 'https://covers.openlibrary.org/';

  final _searchController = TextEditingController();
  final _editions = <OLEditionResult>[];
  final _languages = <String>[];
  String? _selectedLanguage;
  String _query = '';
  bool _onlyEditionsWithCovers = false;
  bool _isLoading = true;
  bool _allLoaded = false;
  bool _hasError = false;
  // used when the edition has no description
  String? _workDescription;

  final _searchTexts = <OLEditionResult, String>{};

  Future<void> _loadEditions() async {
    try {
      while (!_allLoaded) {
        final editions = await OpenLibraryService().getEditions(
          work: widget.olid,
          offset: _editions.length,
          limit: _pageSize,
        );

        if (!mounted) return;

        // next pages go below, so nothing moves while the user is choosing
        setState(() {
          _editions.addAll(sortEditionsByCover(editions));
          _languages.addAll(
            sortEditionLanguages(editions, context.locale)
                .where((language) => !_languages.contains(language)),
          );
          _allLoaded = editions.length < _pageSize;
          _isLoading = !_allLoaded;
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _loadWorkDescription() async {
    try {
      _workDescription =
          (await OpenLibraryService().getWork(widget.olid)).description;
    } catch (error) {
      // the book can still be added without it
    }
  }

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    _loadEditions();
  }

  String _getSearchText(OLEditionResult edition) {
    return _searchTexts[edition] ??= normalizeForSearch([
      edition.title,
      edition.subtitle,
      ...?edition.publishers,
      edition.publishDate,
    ].nonNulls.join(' '));
  }

  List<OLEditionResult> _searchEditions(Iterable<OLEditionResult> editions) {
    final words = normalizeForSearch(_query).split(' ');
    final isbnQuery = _query.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

    return editions.where((edition) {
      final isbns = [...?edition.isbn13, ...?edition.isbn10];
      // 4 digits are a year
      if (isbnQuery.length > 4 &&
          isbns.any((isbn) => isbn.replaceAll('-', '').contains(isbnQuery))) {
        return true;
      }

      return words.every(_getSearchText(edition).contains);
    }).toList();
  }

  List<OLEditionResult> _getVisibleEditions() {
    var editions = _editions;

    if (_selectedLanguage != null) {
      editions = editions
          .where((edition) => getEditionLanguage(edition) == _selectedLanguage)
          .toList();
    }

    if (_onlyEditionsWithCovers) {
      editions = editions.where((edition) => edition.cover != null).toList();
    }

    return _query.isEmpty ? editions : _searchEditions(editions);
  }

  bool _shouldShowRows() {
    if (_selectedLanguage != null || _query.isNotEmpty) return false;
    if (_editions.isEmpty) {
      return widget.editionsCount > _maxEditionsWithoutRows;
    }

    return _editions.length > _maxEditionsWithoutRows && _languages.length > 1;
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query == _query) return;

    setState(() => _query = query);
  }

  void _openLanguage(String language) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedLanguage = language);
  }

  void _closeLanguage() {
    _searchController.clear();
    setState(() => _selectedLanguage = null);
  }

  List<Book> _getSavedBooks(List<Book> books) {
    final workId = Book.parseOLWorkId(widget.olid);

    return books.where((book) => book.olWorkId == workId).toList();
  }

  Set<String> _getEditionIds(List<Book> books) {
    return books.map((book) => book.olEditionId).nonNulls.toSet();
  }

  // a saved edition is not added twice, it opens the book
  void _onEditionPressed(OLEditionResult edition, List<Book> savedBooks) {
    final editionId = Book.parseOLEditionId(edition.key);
    final savedBook =
        savedBooks.where((book) => book.olEditionId == editionId).firstOrNull;

    if (savedBook == null) {
      _saveEdition(edition, savedBooks.isNotEmpty);
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    context.read<CurrentBookCubit>().setBook(savedBook);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookScreen(heroTag: 'saved_${savedBook.id}'),
      ),
    );
  }

  void _saveEdition(OLEditionResult result, bool isWorkSaved) {
    FocusManager.instance.primaryFocus?.unfocus();

    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    final addDate = DateTime.now();

    final book = Book(
      title: result.title ?? widget.title,
      subtitle: result.subtitle,
      author: widget.author,
      pages: result.numberOfPages ?? widget.pagesMedian,
      description: result.description ?? _workDescription,
      status: widget.status,
      favourite: false,
      isbn: (result.isbn13 != null && result.isbn13!.isNotEmpty)
          ? result.isbn13![0]
          : (result.isbn10 != null && result.isbn10!.isNotEmpty)
              ? result.isbn10![0]
              : null,
      olWorkId: Book.parseOLWorkId(widget.olid),
      olEditionId: Book.parseOLEditionId(result.key),
      language: result.languageCode,
      publisher: (result.publishers != null && result.publishers!.isNotEmpty)
          ? result.publishers![0]
          : null,
      originalPublicationYear: widget.firstPublishYear,
      publicationYear: int.tryParse(result.year ?? ''),
      bookFormat: result.physicalFormat ?? defaultBookFormat,
      readings: List<Reading>.empty(growable: true),
      tags: defaultTags.isNotEmpty == true ? defaultTags.join('|||||') : null,
      dateAdded: addDate,
      dateModified: addDate,
    );

    context.read<EditBookCubit>().setBook(book);

    QuickAddSheet(
      coverUrl: result.cover != null
          ? '${coverBaseUrl}b/id/${result.cover}-M.jpg'
          : null,
      editionLine: getEditionLine(result, widget.firstPublishYear),
      isWorkSaved: isWorkSaved,
      onAddPressed: () => _quickAddBook(result.cover),
      onEditPressed: () {
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AddBookScreen(
              fromOpenLibrary: true,
              fromOpenLibraryEdition: true,
              work: result.works?.firstOrNull?.key,
              coverOpenLibraryID: result.cover,
            ),
          ),
        );
      },
    ).show(context);
  }

  void _quickAddBook(int? cover) async {
    final cubit = context.read<EditBookCubit>();
    final reading = cubit.state.readings.firstOrNull;

    if (reading != null && isFinishBeforeStart(reading)) return;

    Navigator.of(context).pop();

    final id = await cubit.addNewBook(null);
    final book = cubit.state.copyWith(id: id);
    if (cover == null || !mounted) return;

    final currentBookCubit = context.read<CurrentBookCubit>();

    try {
      final isSaved = await bookCubit.downloadCover(
        book,
        '${coverBaseUrl}b/id/$cover-L.jpg',
      );

      if (!isSaved) {
        errorSnackBar(LocaleKeys.cover_not_found_in_ol.tr());
        return;
      }
    } catch (error) {
      errorSnackBar(LocaleKeys.download_failed.tr());
      return;
    }

    // the book could be opened from the tile before its cover was saved
    if (currentBookCubit.state.id != id) return;

    final savedBook = await bookCubit.getBook(id);
    if (savedBook != null) currentBookCubit.setBook(savedBook);
  }

  @override
  void initState() {
    super.initState();

    _searchController.addListener(_onSearchChanged);
    _loadEditions();
    _loadWorkDescription();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedLanguage == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _closeLanguage();
      },
      child: KeyboardDismissible(
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              _selectedLanguage == null
                  ? LocaleKeys.choose_edition.tr()
                  : getEditionLanguageName(_selectedLanguage!),
              style: const TextStyle(fontSize: 18),
            ),
          ),
          body: Column(
            children: [
              const SizedBox(height: 10),
              BookTextField(
                controller: _searchController,
                hint: LocaleKeys.search_editions_hint.tr(),
                keyboardType: TextInputType.text,
                maxLength: 99,
                textInputAction: TextInputAction.search,
              ),
              _buildCoversSwitch(),
              Expanded(
                child: StreamBuilder<List<Book>>(
                  stream: bookCubit.allBooks,
                  builder: (context, snapshot) => _buildEditions(
                    _getSavedBooks(snapshot.data ?? []),
                  ),
                ),
              ),
              if (_hasError && _editions.isNotEmpty)
                SafeArea(top: false, child: _buildError()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCoversSwitch() {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Switch.adaptive(
            value: _onlyEditionsWithCovers,
            onChanged: (value) {
              setState(() {
                _onlyEditionsWithCovers = value;
              });
            },
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              LocaleKeys.only_editions_with_covers.tr(),
              style: const TextStyle(fontSize: 16),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildEditions(List<Book> savedBooks) {
    if (_hasError && _editions.isEmpty) return Center(child: _buildError());

    final showRows = _shouldShowRows();
    final editions = _getVisibleEditions();

    if (_isLoading && editions.isEmpty && showRows) {
      return _buildRowsSkeleton();
    }

    if (editions.isEmpty && !_isLoading) {
      return Center(
        child: Text(
          LocaleKeys.no_search_results.tr(),
          style: const TextStyle(fontSize: 18),
        ),
      );
    }

    if (showRows) return _buildRows(editions, savedBooks);

    return OLEditionsGrid(
      // each language starts from the top
      key: ValueKey(_selectedLanguage),
      editions: editions,
      skeletonsCount: _getSkeletonsCount(),
      savedEditionIds: _getEditionIds(savedBooks),
      onEditionPressed: (edition) => _onEditionPressed(edition, savedBooks),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              LocaleKeys.editions_loading_error.tr(),
              style: const TextStyle(fontSize: 16),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: _retryLoading,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(cornerRadius),
              ),
            ),
            child: Text(LocaleKeys.try_again.tr()),
          ),
        ],
      ),
    );
  }

  int _getSkeletonsCount() {
    if (!_isLoading) return 0;

    return _editions.isEmpty
        ? widget.editionsCount.clamp(1, _maxEditionsWithoutRows)
        : 3;
  }

  Widget _buildRows(List<OLEditionResult> editions, List<Book> savedBooks) {
    final editionsByLanguage = <String, List<OLEditionResult>>{};
    for (final edition in editions) {
      editionsByLanguage
          .putIfAbsent(getEditionLanguage(edition), () => [])
          .add(edition);
    }

    final languages = _languages.where(editionsByLanguage.containsKey).toList();

    return Scrollbar(
      child: ListView.builder(
        key: const PageStorageKey('editions_rows'),
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        itemCount: languages.length,
        itemBuilder: (context, index) {
          final language = languages[index];
          final languageEditions = editionsByLanguage[language]!;

          return OLEditionsLanguageRow(
            key: ValueKey(language),
            language: getEditionLanguageName(language),
            // the number is not final until all editions are loaded
            allLabel: _allLoaded
                ? '${LocaleKeys.all_years.tr()} ${languageEditions.length}'
                : LocaleKeys.all_years.tr(),
            editions: languageEditions,
            onAllPressed: () => _openLanguage(language),
            savedEditionIds: _getEditionIds(savedBooks),
            onEditionPressed: (edition) =>
                _onEditionPressed(edition, savedBooks),
          );
        },
      ),
    );
  }

  Widget _buildRowsSkeleton() {
    return AppSkeletonizer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 3,
        itemBuilder: (context, index) => OLEditionsLanguageRow(
          language: 'Language',
          allLabel: 'All 00',
          editions: List.filled(4, BookCardOLEdition.placeholder),
          onAllPressed: () {},
          onEditionPressed: (_) {},
        ),
      ),
    );
  }
}
