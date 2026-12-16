import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/edition_languages.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/default_book_status_cubit.dart';
import 'package:openreads/logic/cubit/default_book_tags_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/add_book_screen/add_book_screen.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/keyboard_dismissable.dart';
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

  // editions without a language or with a rare one
  static const _otherLanguage = '';

  final _searchController = TextEditingController();
  final _editions = <OLEditionResult>[];
  final _languages = <String>[];
  String? _selectedLanguage;
  String _query = '';
  bool _onlyEditionsWithCovers = false;
  bool _isLoading = true;
  bool _allLoaded = false;
  bool _hasError = false;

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
          _editions.addAll(_sortByCover(editions));
          _languages.addAll(_getNewLanguages(editions));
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

  void _retryLoading() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    _loadEditions();
  }

  // editions with covers first
  List<OLEditionResult> _sortByCover(List<OLEditionResult> editions) {
    return [
      ...editions.where((edition) => edition.cover != null),
      ...editions.where((edition) => edition.cover == null),
    ];
  }

  // app language first, then the most common ones
  List<String> _getNewLanguages(List<OLEditionResult> editions) {
    final counts = <String, int>{};
    for (final edition in editions) {
      final language = _getLanguage(edition);
      counts[language] = (counts[language] ?? 0) + 1;
    }

    final languages = counts.keys
        .where((language) => !_languages.contains(language))
        .toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

    return [
      ...languages.where(_isAppLanguage),
      ...languages.where(
        (language) => !_isAppLanguage(language) && language != _otherLanguage,
      ),
      if (languages.contains(_otherLanguage)) _otherLanguage,
    ];
  }

  String _getLanguage(OLEditionResult edition) {
    final code = edition.languageCode;

    return editionLanguages.containsKey(code) ? code! : _otherLanguage;
  }

  bool _isAppLanguage(String language) =>
      editionLanguages[language]?.locale.languageCode ==
      context.locale.languageCode;

  String _getLanguageName(String language) =>
      editionLanguages[language]?.fullName ?? LocaleKeys.other_editions.tr();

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
          .where((edition) => _getLanguage(edition) == _selectedLanguage)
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

  void _saveEdition(OLEditionResult result) {
    FocusManager.instance.primaryFocus?.unfocus();

    final defaultBookFormat = context.read<DefaultBooksFormatCubit>().state;
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    final addDate = DateTime.now();

    final book = Book(
      title: result.title ?? widget.title,
      subtitle: result.subtitle,
      author: widget.author,
      pages: result.numberOfPages,
      status: widget.status,
      favourite: false,
      isbn: (result.isbn13 != null && result.isbn13!.isNotEmpty)
          ? result.isbn13![0]
          : (result.isbn10 != null && result.isbn10!.isNotEmpty)
              ? result.isbn10![0]
              : null,
      olid: (result.key != null) ? result.key!.replaceAll('/books/', '') : null,
      publisher: (result.publishers != null && result.publishers!.isNotEmpty)
          ? result.publishers![0]
          : null,
      publicationYear: widget.firstPublishYear,
      bookFormat: result.physicalFormat ?? defaultBookFormat,
      readings: List<Reading>.empty(growable: true),
      tags: defaultTags.isNotEmpty == true ? defaultTags.join('|||||') : null,
      dateAdded: addDate,
      dateModified: addDate,
    );

    context.read<EditBookCubit>().setBook(book);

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
  }

  @override
  void initState() {
    super.initState();

    _searchController.addListener(_onSearchChanged);
    _loadEditions();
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
                  : _getLanguageName(_selectedLanguage!),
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
              Expanded(child: _buildEditions()),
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

  Widget _buildEditions() {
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

    if (showRows) return _buildRows(editions);

    return OLEditionsGrid(
      // each language starts from the top
      key: ValueKey(_selectedLanguage),
      editions: editions,
      skeletonsCount: _getSkeletonsCount(),
      onEditionPressed: _saveEdition,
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

  Widget _buildRows(List<OLEditionResult> editions) {
    final editionsByLanguage = <String, List<OLEditionResult>>{};
    for (final edition in editions) {
      editionsByLanguage
          .putIfAbsent(_getLanguage(edition), () => [])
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
            language: _getLanguageName(language),
            // the number is not final until all editions are loaded
            allLabel: _allLoaded
                ? '${LocaleKeys.all_years.tr()} ${languageEditions.length}'
                : LocaleKeys.all_years.tr(),
            editions: languageEditions,
            onAllPressed: () => _openLanguage(language),
            onEditionPressed: _saveEdition,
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
