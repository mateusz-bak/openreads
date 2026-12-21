import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/edition_languages.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/model/ol_search_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/motion/grow_in.dart';
import 'package:openreads/ui/common/motion/press_scale.dart';
import 'package:openreads/ui/common/no_cover_card.dart';
import 'package:openreads/ui/search_ol_editions_screen/widgets/widgets.dart';
import 'package:skeletonizer/skeletonizer.dart';

class BookCardOL extends StatefulWidget {
  const BookCardOL({
    super.key,
    required this.result,
    required this.onAllEditionsPressed,
    required this.onAddBookPressed,
    this.savedBooks = const [],
    this.onSavedBookPressed,
    this.downloadingCovers = const {},
  });

  final OLSearchResultDoc result;
  final Function() onAllEditionsPressed;
  final Future<void> Function(
    OLEditionResult? edition,
    String editionLine,
  ) onAddBookPressed;
  // books of this work in the library
  final List<Book> savedBooks;
  final Function(Book book)? onSavedBookPressed;
  // IDs of the saved books whose covers are still downloading
  final Set<int> downloadingCovers;

  @override
  State<BookCardOL> createState() => _BookCardOLState();
}

class _BookCardOLState extends State<BookCardOL>
    with AutomaticKeepAliveClientMixin {
  static const String coverBaseUrl = 'https://covers.openlibrary.org/';
  static const double _coverWidth = 120;
  static const double _coverHeight = 180;
  static const double _coversStackOffset = 6;
  static const double _editionsHeight = 140;
  static const double _editionWidth = 80;
  static const int _editionsLimit = 1000; // the most Open Library allows
  static const double _sectionInset = 5;
  static const double _coverSwapOffset = 40;
  static const double _textSwapOffset = 16;
  static const Curve _swapEnterCurve = Interval(
    0.12,
    1,
    curve: Curves.easeOutBack,
  );

  bool _isAdding = false;
  bool _isExpanded = false;
  bool _isLoadingEditions = false;
  bool _hasEditionsError = false;
  List<OLEditionResult> _editions = [];
  bool _hasAppLanguageEditions = false;
  OLEditionResult? _selectedEdition;
  OLEditionResult? _fullMatchedEdition;
  final Set<String> _loadingCovers = {};

  OLSearchResultDoc get _work => widget.result;

  OLEditionResult? get _edition =>
      _selectedEdition ?? _fullMatchedEdition ?? _work.edition;

  bool get _hasEditions => (_work.editionCount ?? 0) > 1;

  String get _title => _edition?.title ?? _work.title ?? '';

  String? get _subtitle =>
      _edition?.title != null ? _edition!.subtitle : _work.subtitle;

  // the work's title when the edition is a translation
  String? get _originalTitle {
    final title = _work.title;
    if (title == null || title.toLowerCase() == _title.toLowerCase()) {
      return null;
    }

    return title;
  }

  String get _author => _work.authorName?.join(', ') ?? '';

  // a picked edition without a cover shows none, not the work's cover
  int? get _cover => _selectedEdition != null
      ? _selectedEdition!.cover
      : _work.edition?.cover ?? _work.coverI;

  String? get _series {
    final name = _work.seriesName?.firstOrNull;
    if (name == null) return null;

    final position = _work.seriesPosition?.firstOrNull;
    return position != null ? '$name #$position' : name;
  }

  String get _editionLine {
    return [
      editionLanguages[_edition?.languageCode]?.fullName,
      _edition?.publishers?.firstOrNull,
      _edition?.year ?? _work.firstPublishYear?.toString(),
    ].nonNulls.join(' · ');
  }

  // search has no pages and format, they show once the full edition is loaded
  String get _formatAndPages {
    final pages = _edition?.numberOfPages;

    return [
      _getFormatName(_edition?.physicalFormat),
      if (pages != null) '$pages ${LocaleKeys.pages_lowercase.tr()}',
    ].nonNulls.join(' · ');
  }

  @override
  bool get wantKeepAlive => _isExpanded || _selectedEdition != null;

  String? get _editionsLabel => _hasAppLanguageEditions
      ? getEditionLanguageName(getEditionLanguage(_editions.first))
      : null;

  String? _getFormatName(BookFormat? format) {
    switch (format) {
      case BookFormat.paperback:
        return LocaleKeys.book_format_paperback.tr();
      case BookFormat.hardcover:
        return LocaleKeys.book_format_hardcover.tr();
      case BookFormat.ebook:
        return LocaleKeys.book_format_ebook.tr();
      case BookFormat.audiobook:
        return LocaleKeys.book_format_audiobook.tr();
      case null:
        return null;
    }
  }

  Book? _getSavedBook(OLEditionResult? edition) {
    final editionId = Book.parseOLEditionId(edition?.key);

    return widget.savedBooks
        .where((book) => book.olEditionId == editionId)
        .firstOrNull;
  }

  String _getStatusName(BookStatus status) {
    switch (status) {
      case BookStatus.read:
        return LocaleKeys.book_status_finished.tr();
      case BookStatus.inProgress:
        return LocaleKeys.book_status_in_progress.tr();
      case BookStatus.forLater:
        return LocaleKeys.book_status_for_later.tr();
      case BookStatus.unfinished:
        return LocaleKeys.book_status_unfinished.tr();
    }
  }

  Future<void> _onAddBookPressed() async {
    if (_isAdding) return;

    setState(() => _isAdding = true);
    await widget.onAddBookPressed(
      _selectedEdition ?? _fullMatchedEdition,
      _editionLine,
    );

    if (!mounted) return;
    setState(() => _isAdding = false);
  }

  void _toggleEditions() {
    setState(() => _isExpanded = !_isExpanded);
    updateKeepAlive();

    if (_isExpanded && _editions.isEmpty && !_isLoadingEditions) {
      _loadEditions();
    }
  }

  Future<void> _loadEditions() async {
    final work = _work.key;
    if (work == null) return;

    setState(() {
      _isLoadingEditions = true;
      _hasEditionsError = false;
    });

    try {
      final editions = await OpenLibraryService().getEditions(
        work: work,
        offset: 0,
        limit: _editionsLimit,
      );

      if (!mounted) return;

      final appLanguageEditions = editions
          .where(
            (edition) => isAppEditionLanguage(
              getEditionLanguage(edition),
              context.locale,
            ),
          )
          .toList();

      setState(() {
        _hasAppLanguageEditions = appLanguageEditions.isNotEmpty;
        _editions = sortEditionsByCover(
          _hasAppLanguageEditions ? appLanguageEditions : editions,
        );
        _fullMatchedEdition = editions
            .where((edition) => edition.key == _work.edition?.key)
            .firstOrNull;
        _isLoadingEditions = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoadingEditions = false;
        _hasEditionsError = true;
      });
    }
  }

  void _selectEdition(OLEditionResult edition) {
    setState(() => _selectedEdition = edition);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isSkeleton = Skeletonizer.maybeOf(context)?.enabled ?? false;
    final showEditionsBar = _hasEditions && !isSkeleton;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Container(
        padding: EdgeInsets.fromLTRB(10, 10, 10, showEditionsBar ? 0 : 10),
        decoration: BoxDecoration(
          color:
              Theme.of(context).colorScheme.secondaryContainer.withAlpha(120),
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: _hasEditions
                        ? PressScale(
                            builder: (context, onHighlightChanged) => InkWell(
                              onTap: _toggleEditions,
                              onHighlightChanged: onHighlightChanged,
                              splashFactory: NoSplash.splashFactory,
                              highlightColor: Colors.transparent,
                              child: _buildCover(context, isSkeleton),
                            ),
                          )
                        : _buildCover(context, isSkeleton),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildInfo(context),
                        const Spacer(),
                        const SizedBox(height: 10),
                        Visibility(
                          visible: !isSkeleton,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: _buildAddButton(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.savedBooks.isNotEmpty && !isSkeleton)
              _buildSavedBooks(context),
            if (showEditionsBar) _buildEditionsBar(context),
            _buildEditionsSection(context),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context, bool isSkeleton) {
    final cover = _cover;
    final coverUrl = '${coverBaseUrl}b/id/$cover-M.jpg';

    // the cover keeps its own shape, the slot keeps the card from jumping
    return SizedBox(
      width: _coverWidth + _coversStackOffset * 2,
      height: _coverHeight + _coversStackOffset * 2,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: _coverWidth,
            maxHeight: _coverHeight,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_hasEditions && !isSkeleton) ...[
                _buildStackedEdition(context, 2),
                _buildStackedEdition(context, 1),
              ],
              _buildCoverSwitcher(
                context,
                cover,
                cover != null
                    ? Skeleton.replace(
                        replacement: const Bone(
                          width: _coverWidth,
                          height: _coverHeight,
                          uniRadius: 2,
                        ),
                        child: _buildCoverHero(
                          isSkeleton,
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: CachedNetworkImage(
                              imageUrl: coverUrl,
                              fit: BoxFit.contain,
                              fadeInDuration: Duration.zero,
                              fadeOutDuration: context.motion(AppMotion.short),
                              placeholder: (context, url) {
                                _loadingCovers.add(url);

                                return const AppSkeletonizer(
                                  zone: true,
                                  child: Bone(
                                    width: _coverWidth,
                                    height: _coverHeight,
                                    uniRadius: 2,
                                  ),
                                );
                              },
                              // covers already in the cache show up at once
                              imageBuilder: (context, image) {
                                final coverImage = Image(
                                  image: image,
                                  fit: BoxFit.contain,
                                );

                                return _loadingCovers.contains(coverUrl)
                                    ? GrowIn(child: coverImage)
                                    : coverImage;
                              },
                              errorWidget: (context, url, error) =>
                                  NoCoverCard(title: _title),
                            ),
                          ),
                        ),
                      )
                    : SizedBox(
                        width: _coverWidth,
                        height: _coverHeight,
                        child: NoCoverCard(title: _title),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCoverSwitcher(BuildContext context, int? cover, Widget child) {
    final switcher = AnimatedSwitcher(
      duration: context.motion(AppMotion.long),
      reverseDuration: context.motion(AppMotion.medium),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomLeft,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) =>
          _buildSwap(_coverSwapOffset, child, animation),
      // editions without a cover share the no cover card, it doesn't slide
      child: KeyedSubtree(
        key: ValueKey(cover != null ? _edition?.key : null),
        child: child,
      ),
    );

    // AnimatedSize throws when its duration is zero
    if (context.reduceMotion) return switcher;

    // the stacked editions follow the height of the new cover
    return AnimatedSize(
      duration: AppMotion.medium,
      curve: AppMotion.standard,
      alignment: Alignment.bottomLeft,
      clipBehavior: Clip.none,
      child: switcher,
    );
  }

  // the old child slides out to the left, the new one comes in from the right
  Widget _buildSwap(
    double distance,
    Widget child,
    Animation<double> animation,
  ) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final isLeaving = animation.status == AnimationStatus.reverse;
        final progress = isLeaving
            ? 1 - AppMotion.standard.transform(1 - animation.value)
            : _swapEnterCurve.transform(animation.value);
        final offset = distance * (1 - progress);

        return HeroMode(
          enabled: !isLeaving,
          child: Opacity(
            opacity: progress.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(isLeaving ? -offset : offset, 0),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCoverHero(bool isSkeleton, Widget cover) {
    final key = _work.key;
    if (isSkeleton || key == null) return cover;

    return Hero(
      tag: key,
      transitionOnUserGestures: true,
      flightShuttleBuilder: buildCoverHeroFlight,
      child: cover,
    );
  }

  Widget _buildStackedEdition(BuildContext context, int depth) {
    final offset = _coversStackOffset * depth;

    return Positioned(
      left: offset,
      top: -offset,
      right: -offset,
      bottom: offset,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .secondary
              .withAlpha(depth == 1 ? 90 : 50),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildInfo(BuildContext context) {
    final detailsStyle = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurface.withAlpha(179),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: _coversStackOffset * 2),
        if (_series != null)
          Text(
            _series!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: detailsStyle,
          ),
        _buildSwitchingText(
          context,
          _title,
          maxLines: 2,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (_subtitle != null)
          _buildSwitchingText(
            context,
            _subtitle!,
            style: const TextStyle(fontSize: 13),
          ),
        if (_originalTitle != null)
          _buildSwitchingText(
            context,
            _originalTitle!,
            style: detailsStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        const SizedBox(height: 5),
        Text(
          _author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        const SizedBox(height: 5),
        for (final line in [_editionLine, _formatAndPages])
          if (line.isNotEmpty)
            _buildSwitchingText(context, line, style: detailsStyle),
      ],
    );
  }

  Widget _buildSwitchingText(
    BuildContext context,
    String text, {
    int maxLines = 1,
    required TextStyle style,
  }) {
    return AnimatedSwitcher(
      duration: context.motion(AppMotion.long),
      reverseDuration: context.motion(AppMotion.short),
      transitionBuilder: (child, animation) =>
          _buildSwap(_textSwapOffset, child, animation),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [...previous, if (current != null) current],
      ),
      child: Text(
        text,
        key: ValueKey(text),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }

  Widget _buildAddButton(BuildContext context) {
    final savedBook = _getSavedBook(_edition);

    // a saved edition is not added twice, the button opens it
    if (savedBook != null) {
      return FilledButton.tonalIcon(
        onPressed: () => widget.onSavedBookPressed?.call(savedBook),
        style: _buildButtonStyle(),
        icon: _buildSavedIcon(savedBook, 16),
        label: Text(_getStatusName(savedBook.status)),
      );
    }

    return FilledButton(
      onPressed: _onAddBookPressed,
      style: _buildButtonStyle(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: _isAdding ? 0 : 1,
            child: Text(
              widget.savedBooks.isNotEmpty
                  ? LocaleKeys.add_edition.tr()
                  : LocaleKeys.add_book.tr(),
            ),
          ),
          if (_isAdding)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.onPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSavedIcon(Book book, double size) {
    if (!widget.downloadingCovers.contains(book.id)) {
      return Icon(Icons.check, size: size);
    }

    return SizedBox(
      width: size,
      height: size,
      child: const CircularProgressIndicator(strokeWidth: 2),
    );
  }

  Widget _buildSavedBooks(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: 1,
            color: colorScheme.onSurface.withAlpha(25),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _sectionInset,
              10,
              _sectionInset,
              4,
            ),
            child: Text(
              LocaleKeys.in_your_library.tr(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colorScheme.primary,
              ),
            ),
          ),
          for (final book in widget.savedBooks) _buildSavedBook(context, book),
        ],
      ),
    );
  }

  Widget _buildSavedBook(BuildContext context, Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    final coverFile = book.hasCover ? book.getCoverFile() : null;
    final line = [
      book.publisher,
      book.publicationYear?.toString(),
    ].nonNulls.join(' · ');

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => widget.onSavedBookPressed?.call(book),
        borderRadius: BorderRadius.circular(cornerRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _sectionInset,
            vertical: 6,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                height: 36,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: coverFile != null
                      ? Image.file(coverFile, fit: BoxFit.cover)
                      : ColoredBox(
                          color: colorScheme.primaryContainer.withAlpha(80),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  line.isNotEmpty ? line : book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(cornerRadius),
                ),
                child: Row(
                  children: [
                    _buildSavedIcon(book, 14),
                    const SizedBox(width: 4),
                    Text(
                      _getStatusName(book.status),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditionsBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.onSurface.withAlpha(25),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _toggleEditions,
              borderRadius: BorderRadius.circular(cornerRadius),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _sectionInset,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_work.editionCount} ${LocaleKeys.editions_lowercase.tr()}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _isExpanded ? 0.5 : 0,
                      duration: context.motion(AppMotion.short),
                      curve: AppMotion.standard,
                      child: const Icon(Icons.expand_more),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditionsSection(BuildContext context) {
    final child = _isExpanded
        ? _buildEditions(context)
        : const SizedBox(width: double.infinity);

    // AnimatedSize throws when its duration is zero
    if (context.reduceMotion) return child;

    return AnimatedSize(
      duration: AppMotion.medium,
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: child,
    );
  }

  Widget _buildEditions(BuildContext context) {
    if (_hasEditionsError) return _buildEditionsError();

    if (_isLoadingEditions) {
      return AppSkeletonizer(
        child: _buildEditionsContent(
          context,
          editions: List.filled(4, BookCardOLEdition.placeholder),
        ),
      );
    }

    return _buildEditionsContent(
      context,
      editions: _editions,
      label: _editionsLabel,
    );
  }

  Widget _buildEditionsContent(
    BuildContext context, {
    required List<OLEditionResult> editions,
    // only shown as a skeleton while loading
    String? label = 'Language',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (label != null) _buildLanguageName(label),
            const Spacer(),
            Skeleton.keep(
              child: FilledButton.tonal(
                onPressed: widget.onAllEditionsPressed,
                style: _buildButtonStyle(),
                child: Text(LocaleKeys.more_editions.tr()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: _editionsHeight,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: editions.length,
            itemExtent: _editionWidth,
            itemBuilder: (context, index) => BookCardOLEdition(
              edition: editions[index],
              selected: editions[index].key == _edition?.key,
              isSaved: _getSavedBook(editions[index]) != null,
              onPressed: () => _selectEdition(editions[index]),
            ),
          ),
        ),
        const SizedBox(height: 5),
      ],
    );
  }

  Widget _buildLanguageName(String name) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _sectionInset),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildEditionsError() {
    return Padding(
      padding: const EdgeInsets.only(left: _sectionInset, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              LocaleKeys.editions_loading_error.tr(),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: _loadEditions,
            style: _buildButtonStyle(),
            child: Text(LocaleKeys.try_again.tr()),
          ),
        ],
      ),
    );
  }

  ButtonStyle _buildButtonStyle() {
    return FilledButton.styleFrom(
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
    );
  }
}
