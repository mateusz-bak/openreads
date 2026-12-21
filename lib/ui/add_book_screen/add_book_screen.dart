import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/cross_platform/alert_dialog.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
// import 'package:openreads/logic/bloc/pb_sync_bloc/pb_sync_bloc.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/logic/cubit/default_book_tags_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/cover_view_edit.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/barcode_scanner_screen/barcode_scanner_screen.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/common/keyboard_dismissable.dart';

class AddBookScreen extends StatefulWidget {
  const AddBookScreen({
    super.key,
    this.fromOpenLibrary = false,
    this.fromOpenLibraryEdition = false,
    this.editingExistingBook = false,
    this.duplicatingBook = false,
    this.coverOpenLibraryID,
    this.work,
    this.heroTag,
  });

  final bool fromOpenLibrary;
  final bool fromOpenLibraryEdition;
  final bool editingExistingBook;
  final bool duplicatingBook;
  final int? coverOpenLibraryID;
  final String? work;
  final String? heroTag;

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  final _titleCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _authorCtrl = TextEditingController();
  final _pagesCtrl = TextEditingController();
  final _publisherCtrl = TextEditingController();
  final _pubYearCtrl = TextEditingController();
  final _firstPubYearCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _isbnCtrl = TextEditingController();
  final _olWorkIdCtrl = TextEditingController();
  final _olEditionIdCtrl = TextEditingController();

  // readings added after the form opens grow in
  Set<Reading> _readingsOnOpen = {};

  // compared on close to ask before discarding changes
  Map<String, dynamic> _bookOnOpen = {};
  Uint8List? _coverOnOpen;

  final _titleFocus = FocusNode();
  final _authorFocus = FocusNode();
  String? _titleError;
  String? _authorError;
  int _titleGroupOpenRequest = 0;
  int _readingErrorRequest = 0;
  int _firstWrongReading = -1;
  final _myReviewCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _isCoverDownloading = false;
  bool _isTitleGroupOpen = false;

  static const String coverBaseUrl = 'https://covers.openlibrary.org/';
  late final String coverUrl =
      '${coverBaseUrl}b/id/${widget.coverOpenLibraryID}-L.jpg';
  late final String coverPreviewUrl =
      '${coverBaseUrl}b/id/${widget.coverOpenLibraryID}-M.jpg';

  List<String> bookTypes = [
    LocaleKeys.book_format_paperback.tr(),
    LocaleKeys.book_format_hardcover.tr(),
    LocaleKeys.book_format_ebook.tr(),
    LocaleKeys.book_format_audiobook.tr(),
  ];

  void _prefillBookDetails(Book book) {
    _titleCtrl.text = book.title;
    _subtitleCtrl.text = book.subtitle ?? '';
    _authorCtrl.text = book.author;
    _publisherCtrl.text = book.publisher ?? '';
    _pubYearCtrl.text = (book.publicationYear ?? '').toString();
    _firstPubYearCtrl.text = (book.originalPublicationYear ?? '').toString();
    _pagesCtrl.text = (book.pages ?? '').toString();
    _descriptionCtrl.text = book.description ?? '';
    _isbnCtrl.text = book.isbn ?? '';
    _olWorkIdCtrl.text = book.olWorkId ?? '';
    _olEditionIdCtrl.text = book.olEditionId ?? '';
    _myReviewCtrl.text = book.myReview ?? '';
    _notesCtrl.text = book.notes ?? '';

    if (!widget.fromOpenLibrary && !widget.fromOpenLibraryEdition) {
      if (!widget.duplicatingBook) {
        context.read<EditBookCoverCubit>().setCover(book.getCoverBytes());
      }
    }
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
      ),
    );
  }

  bool _validate() {
    final book = context.read<EditBookCubit>().state;

    setState(() {
      _titleError =
          book.title.isEmpty ? LocaleKeys.title_cannot_be_empty.tr() : null;
      _authorError =
          book.author.isEmpty ? LocaleKeys.author_cannot_be_empty.tr() : null;
    });

    if (_titleError != null || _authorError != null) {
      final focus = _titleError != null ? _titleFocus : _authorFocus;

      setState(() => _titleGroupOpenRequest++);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) focus.requestFocus();
      });
      return false;
    }

    final wrongReading = book.readings.indexWhere(isFinishBeforeStart);
    if (wrongReading != -1) {
      setState(() {
        _firstWrongReading = wrongReading;
        _readingErrorRequest++;
      });
      return false;
    }

    return true;
  }

  Map<String, dynamic> _getComparableBook(Book book) {
    // set by the cover download, the cover itself is compared instead
    return book.toJSON()
      ..remove('blur_hash')
      ..remove('has_cover');
  }

  bool _hasChanges(Book book, Uint8List? cover) {
    return !mapEquals(_getComparableBook(book), _bookOnOpen) ||
        !identical(cover, _coverOnOpen);
  }

  void _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) return;

    final discard = await _showDiscardDialog();
    if (discard != true || !mounted) return;

    Navigator.pop(context);
  }

  Future<bool?> _showDiscardDialog() {
    FocusManager.instance.primaryFocus?.unfocus();

    return showDialog<bool>(
      context: context,
      builder: (context) {
        // centred on the whole screen, as the keyboard is closing
        return MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: buildPlatformSpecificAlertDialog(
            title: Text(LocaleKeys.discard_changes.tr()),
            actions: [
              Platform.isIOS
                  ? CupertinoDialogAction(
                      isDefaultAction: true,
                      child: Text(LocaleKeys.cancel.tr()),
                      onPressed: () => Navigator.of(context).pop(false),
                    )
                  : TextButton(
                      child: Text(LocaleKeys.cancel.tr()),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
              Platform.isIOS
                  ? CupertinoDialogAction(
                      isDestructiveAction: true,
                      child: Text(LocaleKeys.discard.tr()),
                      onPressed: () => Navigator.of(context).pop(true),
                    )
                  : TextButton(
                      child: Text(LocaleKeys.discard.tr()),
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
            ],
          ),
        );
      },
    );
  }

  void _saveNewBook(Book book) async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_validate()) return;
    if (await _checkIfWaitForCoverDownload(context) == true) return;
    if (!mounted) return;

    Uint8List? cover;

    book.hasCover == false
        ? context.read<EditBookCoverCubit>().deleteCover(book.id)
        : cover = context.read<EditBookCoverCubit>().state;

    final newBookID = await context.read<EditBookCubit>().addNewBook(cover);
    book = book.copyWith(id: newBookID);
    if (!mounted) return;

    context.read<CurrentBookCubit>().setBook(book);

    // context.read<PbSyncBloc>().add(TriggerSyncEvent(booksToSync: [book]));

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const BookScreen(heroTag: ""),
      ),
      (route) => route.isFirst,
    );
  }

  void _updateBook(Book book) async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_validate()) return;
    if (await _checkIfWaitForCoverDownload(context) == true) return;
    if (!mounted) return;

    book = book.copyWith(dateModified: DateTime.now());
    context.read<EditBookCubit>().setBook(book);

    if (book.hasCover == false) {
      context.read<EditBookCoverCubit>().deleteCover(book.id);
      context.read<EditBookCubit>().updateBook(null, context);
    } else {
      context.read<EditBookCubit>().updateBook(
            context.read<EditBookCoverCubit>().state,
            context,
          );
    }

    // context.read<PbSyncBloc>().add(TriggerSyncEvent(booksToSync: [book]));

    Navigator.pop(context);
  }

  Future<bool?> _checkIfWaitForCoverDownload(BuildContext context) {
    if (_isCoverDownloading) {
      return showDialog<bool>(
        context: context,
        builder: (context) {
          return buildPlatformSpecificAlertDialog(
            title: Text(
              LocaleKeys.cover_still_downloaded.tr(),
            ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              Platform.isIOS
                  ? CupertinoDialogAction(
                      isDefaultAction: true,
                      child:
                          Text(LocaleKeys.wait_for_downloading_to_finish.tr()),
                      onPressed: () {
                        Navigator.of(context).pop(true);
                      },
                    )
                  : TextButton(
                      child:
                          Text(LocaleKeys.wait_for_downloading_to_finish.tr()),
                      onPressed: () {
                        Navigator.of(context).pop(true);
                      },
                    ),
              Platform.isIOS
                  ? CupertinoDialogAction(
                      isDestructiveAction: true,
                      child: Text(LocaleKeys.save_without_cover.tr()),
                      onPressed: () {
                        Navigator.of(context).pop(false);
                      },
                    )
                  : TextButton(
                      child: Text(
                        LocaleKeys.save_without_cover.tr(),
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop(false);
                      },
                    ),
            ],
          );
        },
      );
    } else {
      return Future.value(false);
    }
  }

  void _changeBookType(String? bookType) {
    if (bookType == null) return;

    if (bookType == bookTypes[0]) {
      context.read<EditBookCubit>().setBookFormat(BookFormat.paperback);
    } else if (bookType == bookTypes[1]) {
      context.read<EditBookCubit>().setBookFormat(BookFormat.hardcover);
    } else if (bookType == bookTypes[2]) {
      context.read<EditBookCubit>().setBookFormat(BookFormat.ebook);
    } else if (bookType == bookTypes[3]) {
      context.read<EditBookCubit>().setBookFormat(BookFormat.audiobook);
    } else {
      context.read<EditBookCubit>().setBookFormat(BookFormat.paperback);
    }

    FocusManager.instance.primaryFocus?.unfocus();
  }

  // the background is ready before the full size cover downloads
  void _setBlurHashFromPreview() async {
    try {
      final file = await DefaultCacheManager().getSingleFile(coverPreviewUrl);
      final blurHash = await createBlurHash(await file.readAsBytes());

      if (!mounted || !_isCoverDownloading || blurHash == null) return;

      context.read<EditBookCubit>().setBlurHash(blurHash);
      setState(() {});
    } catch (error) {
      // the full size cover makes the background then
    }
  }

  void _downloadCover() async {
    setState(() {
      _isCoverDownloading = true;
    });

    if (widget.heroTag != null) _setBlurHashFromPreview();

    Uint8List? cover;

    try {
      cover = await OpenLibraryService().getCoverByUrl(coverUrl);
      if (!mounted) return;

      if (cover == null) _showSnackbar(LocaleKeys.cover_not_found_in_ol.tr());
    } catch (error) {
      if (!mounted) return;

      _showSnackbar(LocaleKeys.download_failed.tr());
    }

    if (cover != null) {
      if (context.read<EditBookCubit>().state.blurHash == null) {
        await generateBlurHash(cover, context);
        if (!mounted) return;
      }

      // decoded before the swap, so the cover is drawn in its first frame
      await precacheImage(MemoryImage(cover), context);
      if (!mounted) return;

      context.read<EditBookCubit>().setHasCover(true);
    } else {
      context.read<EditBookCubit>().setBlurHash(null);
    }

    // without a cover it removes the one left from the previous book
    _coverOnOpen = cover;
    context.read<EditBookCoverCubit>().setCover(cover);

    setState(() {
      _isCoverDownloading = false;
    });
  }

  void _downloadWork() async {
    if (_descriptionCtrl.text.isNotEmpty) return;

    if (widget.work != null) {
      final openLibraryWork = await OpenLibraryService().getWork(widget.work!);

      if (!mounted) return;

      setState(() {
        if (openLibraryWork.description != null) {
          _bookOnOpen['description'] = openLibraryWork.description;
          _descriptionCtrl.text = openLibraryWork.description ?? '';
        }
      });
    }
  }

  Widget _buildCover() {
    final hasPreview = widget.heroTag != null;

    return AnimatedSwitcher(
      duration: hasPreview ? Duration.zero : context.motion(AppMotion.medium),
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.standard,
      child: _isCoverDownloading
          ? hasPreview
              ? _buildCoverPreview()
              : const CoverSkeleton()
          : const CoverViewEdit(),
    );
  }

  // the smaller cover from search is cached, so the cover can fly in
  // while the full size one downloads
  Widget _buildCoverPreview() {
    return SizedBox(
      width: CoverViewEdit.width,
      height: CoverViewEdit.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _buildCoverPreviewImage(),
          Positioned(
            right: 4,
            bottom: 4,
            child: _buildCoverDownloadIndicator(),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverDownloadIndicator() {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(51),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: colorScheme.onSecondaryContainer,
      ),
    );
  }

  Widget _buildCoverPreviewImage() {
    return Hero(
      tag: widget.heroTag!,
      transitionOnUserGestures: true,
      flightShuttleBuilder: buildCoverHeroFlight,
      curve: AppMotion.enter,
      reverseCurve: Curves.easeOutCubic.flipped,
      createRectTween: (begin, end) {
        return RectTween(begin: begin, end: end);
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cornerRadius),
        child: CachedNetworkImage(
          imageUrl: coverPreviewUrl,
          width: CoverViewEdit.width,
          height: CoverViewEdit.height,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  _attachListeners() {
    _titleCtrl.addListener(() {
      context.read<EditBookCubit>().setTitle(_titleCtrl.text);

      if (_titleError != null && _titleCtrl.text.isNotEmpty) {
        setState(() => _titleError = null);
      }
    });

    _subtitleCtrl.addListener(() {
      context.read<EditBookCubit>().setSubtitle(_subtitleCtrl.text);
    });

    _authorCtrl.addListener(() {
      context.read<EditBookCubit>().setAuthor(_authorCtrl.text);

      if (_authorError != null && _authorCtrl.text.isNotEmpty) {
        setState(() => _authorError = null);
      }
    });

    _pagesCtrl.addListener(() {
      context.read<EditBookCubit>().setPages(_pagesCtrl.text);
    });

    _descriptionCtrl.addListener(() {
      context.read<EditBookCubit>().setDescription(_descriptionCtrl.text);
    });

    _isbnCtrl.addListener(() {
      context.read<EditBookCubit>().setISBN(_isbnCtrl.text);
    });

    _olWorkIdCtrl.addListener(() {
      context.read<EditBookCubit>().setOLWorkId(_olWorkIdCtrl.text);
    });

    _olEditionIdCtrl.addListener(() {
      context.read<EditBookCubit>().setOLEditionId(_olEditionIdCtrl.text);
    });

    _publisherCtrl.addListener(() {
      context.read<EditBookCubit>().setPublisher(_publisherCtrl.text);
    });

    _pubYearCtrl.addListener(() {
      context.read<EditBookCubit>().setPublicationYear(_pubYearCtrl.text);
    });

    _firstPubYearCtrl.addListener(() {
      context
          .read<EditBookCubit>()
          .setOriginalPublicationYear(_firstPubYearCtrl.text);
    });

    _myReviewCtrl.addListener(() {
      context.read<EditBookCubit>().setMyReview(_myReviewCtrl.text);
    });

    _notesCtrl.addListener(() {
      context.read<EditBookCubit>().setNotes(_notesCtrl.text);
    });
  }

  void _setDefaultTags(Book book) {
    final defaultTags = context.read<DefaultBookTagsCubit>().state;

    if (book.id == null) {
      context.read<EditBookCubit>().setBook(book.copyWith(
            tags: defaultTags.isNotEmpty ? defaultTags.join('|||||') : null,
          ));
    }
  }

  void _setDefaultReading(Book book) {
    if (book.id != null) return;

    context.read<EditBookCubit>().setStatus(book.status);
  }

  void _downloadInitData() {
    if (widget.fromOpenLibrary || widget.fromOpenLibraryEdition) {
      if (widget.coverOpenLibraryID != null) {
        _downloadCover();
      } else {
        // Remove temp cover file if book/edition has no cover
        context.read<EditBookCoverCubit>().setCover(null);
      }

      if (widget.fromOpenLibrary) {
        _downloadWork();
      }
    }
  }

  @override
  void initState() {
    final book = context.read<EditBookCubit>().state;

    _isTitleGroupOpen = book.title.isEmpty;
    _setDefaultTags(book);
    _setDefaultReading(book);
    _readingsOnOpen = context.read<EditBookCubit>().state.readings.toSet();
    _prefillBookDetails(book);
    _attachListeners();
    _downloadInitData();
    _bookOnOpen = _getComparableBook(context.read<EditBookCubit>().state);
    _coverOnOpen = context.read<EditBookCoverCubit>().state;

    super.initState();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _authorCtrl.dispose();
    _pagesCtrl.dispose();
    _publisherCtrl.dispose();
    _pubYearCtrl.dispose();
    _firstPubYearCtrl.dispose();
    _descriptionCtrl.dispose();
    _isbnCtrl.dispose();
    _olWorkIdCtrl.dispose();
    _olEditionIdCtrl.dispose();
    _myReviewCtrl.dispose();
    _notesCtrl.dispose();
    _titleFocus.dispose();
    _authorFocus.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _buildDiscardGuard(
      child: KeyboardDismissible(
        child: Scaffold(
          appBar: _buildAppBar(),
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  _buildTop(),
                  _buildTitleGroup(),
                  const SizedBox(height: 24),
                  _buildReadingCard(),
                  _buildHeading(LocaleKeys.enter_tags.tr()),
                  _buildTags(),
                  _buildHeading(LocaleKeys.review_and_notes.tr()),
                  _buildReviewAndNotes(),
                  const SizedBox(height: 24),
                  _buildDetailsGroup(),
                  const SizedBox(height: 48),
                  const KeyboardGap(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDiscardGuard({required Widget child}) {
    return BlocBuilder<EditBookCoverCubit, Uint8List?>(
      builder: (context, cover) {
        return BlocBuilder<EditBookCubit, Book>(
          builder: (context, book) {
            return PopScope(
              canPop: !_hasChanges(book, cover),
              onPopInvokedWithResult: _onPopInvoked,
              child: child,
            );
          },
        );
      },
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      leading: const CloseButton(),
      title: Text(
        widget.editingExistingBook
            ? LocaleKeys.edit_book.tr()
            : LocaleKeys.add_new_book.tr(),
        style: const TextStyle(fontSize: 18),
      ),
      actions: [
        BlocBuilder<EditBookCubit, Book>(
          builder: (context, state) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: (state.id != null)
                    ? () => _updateBook(state)
                    : () => _saveNewBook(state),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(cornerRadius),
                  ),
                ),
                child: Text(LocaleKeys.save.tr()),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTop() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: -40,
          child: BookFormGlow(fadeIn: widget.heroTag == null),
        ),
        Column(
          children: [
            BookFormSummary(cover: _buildCover()),
            const SizedBox(height: 16),
          ],
        ),
      ],
    );
  }

  Widget _buildHeading(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildTitleGroup() {
    return FormGroup(
      title: LocaleKeys.edit_title_and_author.tr(),
      initiallyOpen: _isTitleGroupOpen,
      openRequest: _titleGroupOpenRequest,
      children: [
        BookTextField(
          minHeight: Constants.formHeight,
          controller: _titleCtrl,
          focusNode: _titleFocus,
          errorText: _titleError,
          hint: LocaleKeys.enter_title.tr(),
          keyboardType: TextInputType.text,
          autofocus: (widget.fromOpenLibrary || widget.editingExistingBook)
              ? false
              : true,
          maxLines: 5,
          maxLength: 255,
          textCapitalization: TextCapitalization.sentences,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        const SizedBox(height: 8),
        BookTextField(
          minHeight: Constants.formHeight,
          controller: _subtitleCtrl,
          hint: LocaleKeys.enter_subtitle.tr(),
          keyboardType: TextInputType.text,
          maxLines: 5,
          maxLength: 255,
          textCapitalization: TextCapitalization.sentences,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<String>>(
          stream: bookCubit.authors,
          builder: (context, AsyncSnapshot<List<String>?> snapshot) {
            return BookTextField(
              minHeight: Constants.formHeight,
              controller: _authorCtrl,
              focusNode: _authorFocus,
              errorText: _authorError,
              hint: LocaleKeys.enter_author.tr(),
              keyboardType: TextInputType.text,
              maxLines: 5,
              maxLength: 255,
              textCapitalization: TextCapitalization.words,
              suggestions: snapshot.data,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            );
          },
        ),
      ],
    );
  }

  Widget _buildReadingCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: _buildReadingCardContent(),
        ),
      ),
    );
  }

  Widget _buildReadingCardContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            LocaleKeys.your_reading.tr(),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        BookStatusRow(
          animDuration: context.motion(AppMotion.medium),
        ),
        BookRatingBar(
          animDuration: context.motion(AppMotion.medium),
        ),
        BlocBuilder<EditBookCubit, Book>(
          builder: (context, state) {
            final isEmpty = state.readings.isEmpty;

            return AnimatedSwitcher(
              duration: context.motion(AppMotion.medium),
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.standard,
              transitionBuilder: (child, animation) {
                final isLeaving = child.key != ValueKey(isEmpty);
                final progress =
                    isLeaving ? animation : kAlwaysCompleteAnimation;

                return FadeTransition(
                  opacity: progress,
                  child: SizeTransition(
                    sizeFactor: progress,
                    alignment: Alignment.topCenter,
                    child: IgnorePointer(ignoring: isLeaving, child: child),
                  ),
                );
              },
              child: Column(
                key: ValueKey(isEmpty),
                children: [
                  ...state.readings.asMap().entries.map(
                    (entry) {
                      return ReadingRow(
                        key: ObjectKey(entry.value),
                        index: entry.key,
                        count: state.readings.length,
                        reading: entry.value,
                        growIn: !_readingsOnOpen.contains(entry.value),
                        showErrorRequest: entry.key == _firstWrongReading
                            ? _readingErrorRequest
                            : 0,
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
        _buildAddNewReadingButton(),
      ],
    );
  }

  Widget _buildAddNewReadingButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: TextButton.icon(
        onPressed: () {
          context.read<EditBookCubit>().addNewReading(Reading());
        },
        icon: const Icon(Icons.add, size: 20),
        label: Text(LocaleKeys.add_additional_reading_time.tr()),
      ),
    );
  }

  Widget _buildTags() {
    return StreamBuilder<List<Book>>(
      stream: bookCubit.allBooks,
      builder: (context, snapshot) {
        return TagsField(
          hint: LocaleKeys.search.tr(),
          allBooks: snapshot.data,
        );
      },
    );
  }

  Widget _buildReviewAndNotes() {
    return Column(
      children: [
        BookTextField(
          minHeight: Constants.formHeight,
          controller: _myReviewCtrl,
          hint: LocaleKeys.my_review.tr(),
          keyboardType: TextInputType.multiline,
          maxLength: Constants.maxLongTextLength,
          hideCounter: false,
          maxLines: 15,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 8),
        BookTextField(
          minHeight: Constants.formHeight,
          controller: _notesCtrl,
          hint: LocaleKeys.notes.tr(),
          keyboardType: TextInputType.multiline,
          maxLength: Constants.maxLongTextLength,
          hideCounter: false,
          maxLines: 15,
          textCapitalization: TextCapitalization.sentences,
        ),
      ],
    );
  }

  String _getDetailsSummary(Book book) {
    return [
      bookTypes[book.bookFormat.index],
      if (book.pages != null)
        '${book.pages} ${LocaleKeys.pages_lowercase.tr()}',
      if (book.isbn != null && book.isbn!.isNotEmpty)
        '${LocaleKeys.isbn.tr()} ${book.isbn}',
    ].join(' · ');
  }

  Widget _buildDetailsGroup() {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) =>
          p.bookFormat != c.bookFormat ||
          p.pages != c.pages ||
          p.isbn != c.isbn,
      builder: (context, book) {
        return FormGroup(
          title: LocaleKeys.book_details.tr(),
          summary: _getDetailsSummary(book),
          children: [
            Row(
              children: [
                Expanded(
                  child: BookTypeDropdown(
                    bookTypes: bookTypes,
                    changeBookType: _changeBookType,
                    padding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
                  ),
                ),
                Expanded(
                  child: BookTextField(
                    minHeight: Constants.formHeight,
                    controller: _pagesCtrl,
                    hint: LocaleKeys.enter_pages.tr(),
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly
                    ],
                    maxLength: 10,
                    padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<String>>(
              stream: bookCubit.publishers,
              builder: (context, AsyncSnapshot<List<String>?> snapshot) {
                return BookTextField(
                  minHeight: Constants.formHeight,
                  controller: _publisherCtrl,
                  hint: LocaleKeys.enter_publisher.tr(),
                  keyboardType: TextInputType.text,
                  maxLines: 5,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.sentences,
                  suggestions: snapshot.data,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                );
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildYearField(
                    _firstPubYearCtrl,
                    LocaleKeys.first_published.tr(),
                    const EdgeInsets.fromLTRB(8, 0, 4, 0),
                  ),
                ),
                Expanded(
                  child: _buildYearField(
                    _pubYearCtrl,
                    LocaleKeys.enter_publication_year.tr(),
                    const EdgeInsets.fromLTRB(4, 0, 8, 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BookTextField(
              minHeight: Constants.formHeight,
              controller: _descriptionCtrl,
              hint: LocaleKeys.enter_description.tr(),
              keyboardType: TextInputType.multiline,
              maxLength: Constants.maxLongTextLength,
              hideCounter: false,
              maxLines: 15,
              textCapitalization: TextCapitalization.sentences,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: BookTextField(
                    minHeight: Constants.formHeight,
                    controller: _isbnCtrl,
                    hint: LocaleKeys.isbn.tr(),
                    textCapitalization: TextCapitalization.characters,
                    keyboardType: TextInputType.text,
                    maxLength: 20,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                  ),
                ),
                _buildBarcodeButton(),
                const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 8),
            BookTextField(
              minHeight: Constants.formHeight,
              controller: _olWorkIdCtrl,
              hint: LocaleKeys.ol_work_id.tr(),
              keyboardType: TextInputType.text,
              maxLength: 20,
              textCapitalization: TextCapitalization.characters,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            const SizedBox(height: 8),
            BookTextField(
              minHeight: Constants.formHeight,
              controller: _olEditionIdCtrl,
              hint: LocaleKeys.ol_edition_id.tr(),
              keyboardType: TextInputType.text,
              maxLength: 20,
              textCapitalization: TextCapitalization.characters,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ],
        );
      },
    );
  }

  Widget _buildYearField(
    TextEditingController controller,
    String hint,
    EdgeInsets padding,
  ) {
    return BookTextField(
      minHeight: Constants.formHeight,
      controller: controller,
      hint: hint,
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      inputFormatters: <TextInputFormatter>[
        // allow optional leading '-' for BCE years
        FilteringTextInputFormatter.allow(RegExp(r'^-?\d{0,4}')),
      ],
      // allow space for a leading '-' (e.g. -500)
      maxLength: 5,
      padding: padding,
    );
  }

  Widget _buildBarcodeButton() {
    return Opacity(
      opacity: (Platform.isAndroid || Platform.isIOS) ? 1.0 : 0.5,
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: () async {
          if (!(Platform.isAndroid || Platform.isIOS)) {
            errorSnackBar(
                LocaleKeys.action_not_supported_on_platform_error.tr());
            return;
          }

          final isbn = await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (context) => const BarcodeScannerScreen(),
            ),
          );

          if (!mounted) return;

          if (isbn != null) {
            setState(() {
              _isbnCtrl.text = isbn;
            });
          }
        },
        child: Container(
          height: 60,
          width: 60,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cornerRadius),
            color:
                Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
          ),
          child: Icon(
            FontAwesomeIcons.barcode.data,
            size: 28,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
