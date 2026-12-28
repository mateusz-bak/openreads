import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/main.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/bloc/open_library_search_bloc/open_library_search_bloc.dart';
import 'package:openreads/logic/cubit/default_book_status_cubit.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/logic/cubit/default_book_tags_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_search_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/add_book_screen/add_book_screen.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/barcode_scanner_screen/barcode_scanner_screen.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/keyboard_dismissable.dart';
import 'package:openreads/ui/common/quick_add_sheet.dart';
import 'package:openreads/ui/search_ol_editions_screen/search_ol_editions_screen.dart';
import 'package:openreads/ui/search_ol_screen/widgets/widgets.dart';

class SearchOLScreen extends StatefulWidget {
  const SearchOLScreen({
    super.key,
    this.scan = false,
    required this.status,
  });

  final bool scan;
  final BookStatus status;

  @override
  State<SearchOLScreen> createState() => _SearchOLScreenState();
}

class _SearchOLScreenState extends State<SearchOLScreen>
    with AutomaticKeepAliveClientMixin {
  static const String coverBaseUrl = 'https://covers.openlibrary.org/';

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  int offset = 0;
  final _pageSize = 10;
  String? _searchTerm;
  int? numberOfResults;
  int searchTimestamp = 0;

  bool searchActivated = false;
  bool _searchingISBN = false;
  bool _searchingISBNError = false;

  // IDs of added books whose covers are still downloading
  final Set<int> _coverDownloads = {};

  late final _pagingController = PagingController<int, OLSearchResultDoc>(
    fetchPage: (pageKey) => _fetchPage(pageKey),
    getNextPageKey: (state) =>
        state.lastPageIsEmpty ? null : state.nextIntPageKey,
  );

  void _saveNoEdition({
    required String title,
    String? subtitle,
    required String author,
    int? firstPublishYear,
    int? pagesMedian,
    int? cover,
    List<String>? isbn,
    String? olid,
    String? description,
    String? heroTag,
    required String editionLine,
    required bool isWorkSaved,
  }) {
    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    final book = Book(
      title: title,
      subtitle: subtitle,
      author: author,
      status: widget.status,
      favourite: false,
      pages: pagesMedian,
      description: description,
      isbn: (isbn != null && isbn.isNotEmpty) ? isbn[0] : null,
      olWorkId: Book.parseOLWorkId(olid),
      originalPublicationYear: firstPublishYear,
      bookFormat: defaultBookFormat,
      readings: List<Reading>.empty(growable: true),
      tags: defaultTags.isNotEmpty ? defaultTags.join('|||||') : null,
      dateAdded: DateTime.now(),
      dateModified: DateTime.now(),
    );

    context.read<EditBookCubit>().setBook(book);

    _showQuickAddSheet(
      cover: cover,
      work: olid,
      editionLine: editionLine,
      isWorkSaved: isWorkSaved,
      openForm: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddBookScreen(
            fromOpenLibrary: true,
            coverOpenLibraryID: cover,
            work: olid,
            heroTag: heroTag,
          ),
        ),
      ),
    );
  }

  void _saveEdition({
    required OLEditionResult result,
    required int? cover,
    String? work,
    String? authors,
    int? firstPublishYear,
    int? pagesMedian,
    String? workDescription,
    String? heroTag,
    required String editionLine,
    required bool isWorkSaved,
  }) {
    if (!mounted) return;

    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    final addDate = DateTime.now();

    final book = Book(
      title: result.title!,
      subtitle: result.subtitle,
      author: authors ?? '',
      pages: result.numberOfPages ?? pagesMedian,
      description: result.description ?? workDescription,
      publisher: result.publishers?.firstOrNull,
      status: widget.status,
      favourite: false,
      isbn: (result.isbn13 != null && result.isbn13!.isNotEmpty)
          ? result.isbn13![0]
          : (result.isbn10 != null && result.isbn10!.isNotEmpty)
              ? result.isbn10![0]
              : null,
      olWorkId: Book.parseOLWorkId(work),
      olEditionId: Book.parseOLEditionId(result.key),
      language: result.languageCode,
      originalPublicationYear: firstPublishYear,
      publicationYear: int.tryParse(result.year ?? ''),
      bookFormat: result.physicalFormat ?? defaultBookFormat,
      readings: List<Reading>.empty(growable: true),
      tags: defaultTags.isNotEmpty == true ? defaultTags.join('|||||') : null,
      dateAdded: addDate,
      dateModified: addDate,
    );

    context.read<EditBookCubit>().setBook(book);

    _showQuickAddSheet(
      cover: cover,
      work: work,
      editionLine: editionLine,
      isWorkSaved: isWorkSaved,
      openForm: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AddBookScreen(
            fromOpenLibrary: true,
            fromOpenLibraryEdition: true,
            work: work,
            coverOpenLibraryID: cover,
            heroTag: heroTag,
          ),
        ),
      ),
    );
  }

  void _showQuickAddSheet({
    required int? cover,
    required String? work,
    required String editionLine,
    required bool isWorkSaved,
    required Function() openForm,
  }) {
    QuickAddSheet(
      coverUrl: cover != null ? '${coverBaseUrl}b/id/$cover-M.jpg' : null,
      editionLine: editionLine,
      isWorkSaved: isWorkSaved,
      onAddPressed: () => _quickAddBook(cover),
      onEditPressed: () {
        Navigator.of(context).pop();
        openForm();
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
    if (!mounted) return;

    if (cover != null) _downloadCover(book, cover);
  }

  void _downloadCover(Book book, int cover) async {
    setState(() => _coverDownloads.add(book.id!));

    try {
      final isSaved = await bookCubit.downloadCover(
        book,
        '${coverBaseUrl}b/id/$cover-L.jpg',
      );

      isSaved
          ? await _showCoverInOpenBook(book.id!)
          : errorSnackBar(LocaleKeys.cover_not_found_in_ol.tr());
    } catch (error) {
      errorSnackBar(LocaleKeys.download_failed.tr());
    }

    if (!mounted) return;
    setState(() => _coverDownloads.remove(book.id));
  }

  // the book could be opened from the card before its cover was saved
  Future<void> _showCoverInOpenBook(int id) async {
    final currentBookCubit = context.read<CurrentBookCubit>();
    if (currentBookCubit.state.id != id) return;

    final book = await bookCubit.getBook(id);
    if (book != null) currentBookCubit.setBook(book);
  }

  void _openSavedBook(Book book) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<CurrentBookCubit>().setBook(book);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookScreen(heroTag: 'saved_${book.id}'),
      ),
    );
  }

  Future<List<OLSearchResultDoc>> _fetchPage(int pageKey) async {
    final searchTimestampSaved = DateTime.now().millisecondsSinceEpoch;
    searchTimestamp = searchTimestampSaved;

    try {
      if (_searchTerm == null) return [];

      final newItems = await OpenLibraryService().getResults(
        query: _searchTerm!,
        offset: (pageKey - 1) * _pageSize,
        limit: _pageSize,
        searchType: _getOLSearchTypeEnum(
          context.read<OpenLibrarySearchBloc>().state,
        ),
        language: context.locale.languageCode,
      );

      // Used to cancel the request if a new search is startedpageKey
      // to avoid showing results from a previous search
      if (searchTimestamp != searchTimestampSaved) return [];

      setState(() {
        numberOfResults = newItems.numFound;
      });

      return newItems.docs;
    } catch (error) {
      if (mounted && numberOfResults == null) {
        setState(() => numberOfResults = 0);
      }

      // TODO: Handle error and show message to user
      return [];
    }
  }

  void _startNewSearch() {
    if (_searchController.text.isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _searchingISBNError = false;
      _searchingISBN = false;
      searchActivated = true;
      numberOfResults = null;
    });

    if (context.read<OpenLibrarySearchBloc>().state is OpenLibrarySearchISBN) {
      final isbn = _searchController.text.replaceAll('-', '').trim();
      _searchByISBN(isbn);
    } else {
      _searchTerm = _searchController.text;

      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      _pagingController.refresh();
    }
  }

  void _searchByISBN(String isbn) async {
    setState(() {
      _searchingISBNError = false;
      _searchingISBN = true;
    });
    final edition = await OpenLibraryService().getEditionByISBN(isbn: isbn);
    final firstPublishYearLookup = _getFirstPublishYear(edition?.key);

    final authorKeys = List<String>.empty(growable: true);
    for (final author in edition?.authors ?? []) {
      if (author.key != null) authorKeys.add(author.key!);
    }

    final workKey = edition?.works != null && edition!.works!.isNotEmpty
        ? edition.works![0].key
        : null;
    String? workDescription;
    if (workKey != null) {
      try {
        final work = await OpenLibraryService().getWork(workKey);
        workDescription = work.description;

        // many editions have no authors, they are only listed in the work
        if (authorKeys.isEmpty) authorKeys.addAll(work.authorKeys ?? []);
      } catch (error) {
        // the book can still be added without authors
      }
    }

    final authorResults = await Future.wait(
      authorKeys.map((key) => OpenLibraryService().getAuthor(key: key)),
    );

    final authors = List<String>.empty(growable: true);
    for (final authorResult in authorResults) {
      if (authorResult?.name != null) {
        authors.add(authorResult!.name!);
      }
    }

    final firstPublishYear = await firstPublishYearLookup;

    if (edition != null) {
      setState(() {
        searchActivated = false;
      });

      final editionId = Book.parseOLEditionId(edition.key);
      final workId = Book.parseOLWorkId(workKey);
      final books = await bookCubit.allBooks.first;
      if (!mounted) return;

      final savedBook = books
          .where((book) => editionId != null && book.olEditionId == editionId)
          .firstOrNull;
      if (savedBook != null) {
        _openSavedBook(savedBook);
        return;
      }

      _saveEdition(
        result: edition,
        cover: edition.cover,
        work: workKey,
        authors: authors.join(', '),
        firstPublishYear: firstPublishYear,
        workDescription: workDescription,
        editionLine: getEditionLine(edition, firstPublishYear),
        isWorkSaved: books.any(
          (book) => workId != null && book.olWorkId == workId,
        ),
      );
    } else {
      setState(() {
        _searchingISBN = false;
        _searchingISBNError = true;
      });
    }
  }

  void _startScanner() async {
    if (!(Platform.isAndroid || Platform.isIOS)) {
      errorSnackBar(LocaleKeys.action_not_supported_on_platform_error.tr());
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    context.read<OpenLibrarySearchBloc>().add(const OpenLibrarySearchSetISBN());

    final isbn = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
    );

    if (!mounted) return;

    if (isbn != null) {
      setState(() {
        _searchingISBNError = false;
        searchActivated = true;
        _searchController.text = isbn;
      });

      _searchTerm = isbn;
      // _pagingController.refresh();
      _searchByISBN(isbn);
    }
  }

  OLSearchType _getOLSearchTypeEnum(OpenLibrarySearchState state) {
    if (state is OpenLibrarySearchGeneral) {
      return OLSearchType.general;
    } else if (state is OpenLibrarySearchAuthor) {
      return OLSearchType.author;
    } else if (state is OpenLibrarySearchTitle) {
      return OLSearchType.title;
    } else if (state is OpenLibrarySearchISBN) {
      return OLSearchType.isbn;
    } else {
      return OLSearchType.general;
    }
  }

  _changeSearchType(OLSearchType? value) async {
    final openLibrarySearchBloc = context.read<OpenLibrarySearchBloc>();

    switch (value) {
      case OLSearchType.author:
        openLibrarySearchBloc.add(const OpenLibrarySearchSetAuthor());
        break;
      case OLSearchType.title:
        openLibrarySearchBloc.add(const OpenLibrarySearchSetTitle());
        break;
      case OLSearchType.isbn:
        openLibrarySearchBloc.add(const OpenLibrarySearchSetISBN());
        break;
      default:
        openLibrarySearchBloc.add(const OpenLibrarySearchSetGeneral());
        break;
    }

    // Delay for the state to be updated
    await Future.delayed(const Duration(milliseconds: 100));

    _startNewSearch();
  }

  // Used when search results are empty
  _addBookManually() {
    FocusManager.instance.primaryFocus?.unfocus();

    final searchType = _getOLSearchTypeEnum(
      context.read<OpenLibrarySearchBloc>().state,
    );
    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    final book = Book(
      title: searchType == OLSearchType.title ? _searchController.text : '',
      author: searchType == OLSearchType.author ? _searchController.text : '',
      status: widget.status,
      isbn: searchType == OLSearchType.isbn ? _searchController.text : null,
      bookFormat: defaultBookFormat,
      readings: List<Reading>.empty(growable: true),
      tags: defaultTags.isNotEmpty ? defaultTags.join('|||||') : null,
      dateAdded: DateTime.now(),
      dateModified: DateTime.now(),
    );

    context.read<EditBookCubit>().setBook(book);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AddBookScreen(fromOpenLibrary: true),
      ),
    );
  }

  List<String> _getIsbns(OLSearchResultDoc item) {
    return [...?item.edition?.isbn13, ...?item.edition?.isbn10];
  }

  // editions have no first publish year
  Future<int?> _getFirstPublishYear(String? editionKey) async {
    final editionId = Book.parseOLEditionId(editionKey);
    if (editionId == null) return null;

    try {
      final work = await OpenLibraryService().getWorkByQuery(
        'edition_key:$editionId',
      );
      return work?.firstPublishYear;
    } catch (error) {
      // the book can still be added without it
      return null;
    }
  }

  Future<String?> _getWorkDescription(String? work) async {
    if (work == null) return null;

    try {
      return (await OpenLibraryService().getWork(work)).description;
    } catch (error) {
      return null;
    }
  }

  Future<void> _onAddResultPressed(
    OLSearchResultDoc item,
    OLEditionResult? pickedEdition,
    String editionLine,
    bool isWorkSaved,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final authors = item.authorName?.join(', ') ?? '';

    // search has no pages, format and description, the edition page and
    // the work have them
    final workDescription = _getWorkDescription(item.key);
    final key = item.edition?.key;
    OLEditionResult? edition = pickedEdition;
    try {
      if (edition == null && key != null) {
        edition = await OpenLibraryService().getEdition(key: key);
      }
    } catch (error) {
      // the book is still added, with the details search returned
    }
    edition ??= item.edition;
    final description = edition?.description ?? await workDescription;

    if (!mounted) return;

    if (edition?.title == null) {
      _saveNoEdition(
        title: item.title ?? '',
        subtitle: item.subtitle,
        author: authors,
        pagesMedian: item.medianPages,
        isbn: _getIsbns(item),
        olid: item.key,
        description: description,
        firstPublishYear: item.firstPublishYear,
        cover: item.coverI,
        heroTag: item.key,
        editionLine: editionLine,
        isWorkSaved: isWorkSaved,
      );
      return;
    }

    _saveEdition(
      result: edition!,
      cover: edition.key == item.edition?.key
          ? edition.cover ?? item.coverI
          : edition.cover,
      work: item.key,
      authors: authors,
      firstPublishYear: item.firstPublishYear,
      pagesMedian: item.medianPages,
      workDescription: description,
      heroTag: item.key,
      editionLine: editionLine,
      isWorkSaved: isWorkSaved,
    );
  }

  _onChooseEditionPressed(OLSearchResultDoc item) {
    FocusManager.instance.primaryFocus?.unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchOLEditionsScreen(
          status: widget.status,
          editionsCount: item.editionCount ?? 0,
          title: item.title!,
          subtitle: item.subtitle,
          author: (item.authorName != null && item.authorName!.isNotEmpty)
              ? item.authorName!.join(', ')
              : '',
          pagesMedian: item.medianPages,
          isbn: _getIsbns(item),
          olid: item.key!,
          firstPublishYear: item.firstPublishYear,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.scan) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startScanner());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _pagingController.dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return KeyboardDismissible(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            LocaleKeys.add_search.tr(),
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            Opacity(
              opacity: (Platform.isAndroid || Platform.isIOS) ? 1.0 : 0.5,
              child: IconButton(
                onPressed: _startScanner,
                icon: const FaIcon(FontAwesomeIcons.camera, size: 18),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            _buildSearchField(context),
            Expanded(
              child: Scrollbar(
                controller: _scrollController,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          _buildSearchTypeChips(),
                          _buildDivider(),
                          _buildNumberOfResults(),
                        ],
                      ),
                    ),
                    if (searchActivated)
                      _searchingISBN
                          ? SliverFillRemaining(
                              hasScrollBody: false,
                              child: _buildFirstPageProgressIndicator(context),
                            )
                          : _searchingISBNError
                              ? SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: _buildNoItemsFoundIndicator(),
                                )
                              : _buildSearchResults(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    return PagingListener(
      controller: _pagingController,
      builder: (context, state, fetchNextPage) =>
          PagedSliverList<int, OLSearchResultDoc>(
        state: state,
        fetchNextPage: fetchNextPage,
        builderDelegate: PagedChildBuilderDelegate<OLSearchResultDoc>(
          firstPageProgressIndicatorBuilder: (_) => _buildResultsSkeleton(5),
          newPageProgressIndicatorBuilder: (_) => _buildResultsSkeleton(1),
          noItemsFoundIndicatorBuilder: (_) => _buildNoItemsFoundIndicator(),
          itemBuilder: (context, item, index) => _buildResultCard(item),
        ),
      ),
    );
  }

  Center _buildFirstPageProgressIndicator(BuildContext context) {
    return Center(
      child: Platform.isIOS
          ? CupertinoActivityIndicator(
              radius: 20,
              color: Theme.of(context).colorScheme.primary,
            )
          : LoadingAnimationWidget.staggeredDotsWave(
              color: Theme.of(context).colorScheme.primary,
              size: 42,
            ),
    );
  }

  Widget _buildResultsSkeleton(int count) {
    return Align(
      alignment: Alignment.topCenter,
      child: AppSkeletonizer(
        child: Column(
          children: List.generate(
            count,
            (_) => BookCardOL(
              result: OLSearchResultDoc(
                title: 'Placeholder book title',
                authorName: ['Author name'],
                coverI: 1,
                editionCount: 3,
                medianPages: 300,
                firstPublishYear: 2000,
              ),
              onAddBookPressed: (_, __) async {},
              onAllEditionsPressed: () {},
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(OLSearchResultDoc item) {
    final workId = Book.parseOLWorkId(item.key);

    return StreamBuilder<List<Book>>(
        stream: bookCubit.allBooks,
        builder: (context, snapshot) {
          final savedBooks = workId == null
              ? <Book>[]
              : (snapshot.data ?? [])
                  .where((book) => book.olWorkId == workId)
                  .toList();

          return BookCardOL(
            key: ValueKey(item.key),
            result: item,
            onAddBookPressed: (edition, editionLine) => _onAddResultPressed(
              item,
              edition,
              editionLine,
              savedBooks.isNotEmpty,
            ),
            savedBooks: savedBooks,
            downloadingCovers: _coverDownloads,
            onSavedBookPressed: _openSavedBook,
            onAllEditionsPressed: () => _onChooseEditionPressed(item),
          );
        });
  }

  Center _buildNoItemsFoundIndicator() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(
              cornerRadius,
            ),
            onTap: _addBookManually,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Text(
                    LocaleKeys.no_search_results.tr(),
                    style: const TextStyle(
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    LocaleKeys.click_to_add_book_manually.tr(),
                    style: const TextStyle(
                      fontSize: 14,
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

  SingleChildRenderObjectWidget _buildNumberOfResults() {
    final loading = searchActivated &&
        numberOfResults == null &&
        !_searchingISBN &&
        !_searchingISBNError;

    return (loading || (numberOfResults != null && numberOfResults! != 0))
        ? Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    loading
                        ? const AppSkeletonizer(
                            child: Text(
                              '000 results',
                              style: TextStyle(fontSize: 12),
                            ),
                          )
                        : Text(
                            '$numberOfResults ${LocaleKeys.results_lowercase.tr()}',
                            style: const TextStyle(fontSize: 12),
                          ),
                  ],
                ),
              ],
            ),
          )
        : const SizedBox();
  }

  Padding _buildDivider() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Divider(height: 3),
    );
  }

  Padding _buildSearchTypeChips() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 5),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: BlocBuilder<OpenLibrarySearchBloc, OpenLibrarySearchState>(
          builder: (context, state) {
            return Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < 4; i++)
                  OLSearchTypeChip(
                    searchType: OLSearchType.values[i],
                    activeSearchType: _getOLSearchTypeEnum(state),
                    onSelected: _changeSearchType,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Padding _buildSearchField(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 10, 10, 5),
      child: Row(
        children: [
          Expanded(
            child: BookTextField(
              controller: _searchController,
              keyboardType: TextInputType.name,
              maxLength: 99,
              autofocus: true,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _startNewSearch(),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _startNewSearch,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(cornerRadius),
                ),
              ),
              child: Text(
                LocaleKeys.search.tr(),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
