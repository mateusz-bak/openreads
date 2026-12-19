import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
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
  final _tagsCtrl = TextEditingController();
  final _myReviewCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _isCoverDownloading = false;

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
    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    final book = context.read<EditBookCubit>().state;

    if (book.title.isEmpty) {
      _showSnackbar(LocaleKeys.title_cannot_be_empty.tr());
      return false;
    }

    if (book.author.isEmpty) {
      _showSnackbar(LocaleKeys.author_cannot_be_empty.tr());
      return false;
    }
    for (final reading in book.readings) {
      if (reading.startDate != null && reading.finishDate != null) {
        if (reading.finishDate!.isBefore(reading.startDate!)) {
          _showSnackbar(LocaleKeys.finish_date_before_start.tr());
          return false;
        }
      }
    }

    return true;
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
    context.read<EditBookCoverCubit>().setCover(cover);

    setState(() {
      _isCoverDownloading = false;
    });
  }

  void _downloadWork() async {
    if (widget.work != null) {
      final openLibraryWork = await OpenLibraryService().getWork(widget.work!);

      if (!mounted) return;

      setState(() {
        if (openLibraryWork.description != null) {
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
          : CoverViewEdit(fadeInBackground: !hasPreview),
    );
  }

  // the smaller cover from search is cached, so the cover can fly in
  // while the full size one downloads
  Widget _buildCoverPreview() {
    final blurHash = context.read<EditBookCubit>().state.blurHash;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AspectRatio(
        aspectRatio: 1.2,
        child: Stack(
          children: [
            if (blurHash != null)
              Positioned.fill(child: CoverBackground(blurHash: blurHash)),
            Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(builder: (context, constraints) {
                return Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _buildCoverPreviewImage(constraints),
                      Positioned(
                        right: 5,
                        bottom: 5,
                        child: _buildCoverDownloadIndicator(),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverDownloadIndicator() {
    return Container(
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        shape: BoxShape.circle,
      ),
      child: const CircularProgressIndicator(strokeWidth: 2),
    );
  }

  Widget _buildCoverPreviewImage(BoxConstraints constraints) {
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
          height: constraints.maxHeight,
          fit: BoxFit.contain,
          placeholder: (context, url) => SizedBox(
            width: constraints.maxHeight * 2 / 3,
            height: constraints.maxHeight,
          ),
        ),
      ),
    );
  }

  void _addNewTag() {
    final tag = _tagsCtrl.text;

    if (tag.isEmpty) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }

    context.read<EditBookCubit>().addNewTag(_tagsCtrl.text);

    _tagsCtrl.clear();
  }

  void _unselectTag(String tag) {
    context.read<EditBookCubit>().removeTag(tag);
  }

  _attachListeners() {
    _titleCtrl.addListener(() {
      context.read<EditBookCubit>().setTitle(_titleCtrl.text);
    });

    _subtitleCtrl.addListener(() {
      context.read<EditBookCubit>().setSubtitle(_subtitleCtrl.text);
    });

    _authorCtrl.addListener(() {
      context.read<EditBookCubit>().setAuthor(_authorCtrl.text);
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

    _setDefaultTags(book);
    _prefillBookDetails(book);
    _attachListeners();
    _downloadInitData();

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
    _tagsCtrl.dispose();
    _myReviewCtrl.dispose();
    _notesCtrl.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardDismissible(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.editingExistingBook
                ? LocaleKeys.edit_book.tr()
                : LocaleKeys.add_new_book.tr(),
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            BlocBuilder<EditBookCubit, Book>(
              builder: (context, state) {
                return TextButton(
                  onPressed: (state.id != null)
                      ? () => _updateBook(state)
                      : () => _saveNewBook(state),
                  child: Text(
                    LocaleKeys.save.tr(),
                    style: const TextStyle(fontSize: 16),
                  ),
                );
              },
            )
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: <Widget>[
                _buildCover(),
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Divider(),
                ),
                BookTextField(
                  controller: _titleCtrl,
                  hint: LocaleKeys.enter_title.tr(),
                  icon: Icons.book,
                  keyboardType: TextInputType.text,
                  autofocus:
                      (widget.fromOpenLibrary || widget.editingExistingBook)
                          ? false
                          : true,
                  maxLines: 5,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 10),
                BookTextField(
                  controller: _subtitleCtrl,
                  hint: LocaleKeys.enter_subtitle.tr(),
                  icon: Icons.book,
                  keyboardType: TextInputType.text,
                  maxLines: 5,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 10),
                StreamBuilder<List<String>>(
                    stream: bookCubit.authors,
                    builder: (context, AsyncSnapshot<List<String>?> snapshot) {
                      return BookTextField(
                        controller: _authorCtrl,
                        hint: LocaleKeys.enter_author.tr(),
                        icon: Icons.person,
                        keyboardType: TextInputType.text,
                        maxLines: 5,
                        maxLength: 255,
                        textCapitalization: TextCapitalization.words,
                        suggestions: snapshot.data,
                      );
                    }),
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Divider(),
                ),
                BookStatusRow(
                  animDuration: context.motion(AppMotion.medium),
                  defaultHeight: Constants.formHeight,
                ),
                const SizedBox(height: 10),
                BookRatingBar(
                  animDuration: context.motion(AppMotion.medium),
                ),
                BlocBuilder<EditBookCubit, Book>(
                  builder: (context, state) {
                    return Column(
                      children: [
                        ...state.readings.asMap().entries.map(
                          (entry) {
                            return ReadingRow(
                              index: entry.key,
                              reading: entry.value,
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
                _buildAddNewReadingButton(context),
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Divider(),
                ),
                Row(
                  children: [
                    Expanded(
                      child: BookTypeDropdown(
                        bookTypes: bookTypes,
                        changeBookType: _changeBookType,
                        padding: const EdgeInsets.fromLTRB(10, 0, 5, 0),
                      ),
                    ),
                    Expanded(
                      child: BookTextField(
                        controller: _pagesCtrl,
                        hint: LocaleKeys.enter_pages.tr(),
                        icon: FontAwesomeIcons.solidFileLines.data,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        maxLength: 10,
                        padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StreamBuilder<List<String>>(
                    stream: bookCubit.publishers,
                    builder: (context, AsyncSnapshot<List<String>?> snapshot) {
                      return BookTextField(
                        controller: _publisherCtrl,
                        hint: LocaleKeys.enter_publisher.tr(),
                        icon: Icons.library_books,
                        keyboardType: TextInputType.text,
                        maxLines: 5,
                        maxLength: 255,
                        textCapitalization: TextCapitalization.sentences,
                        suggestions: snapshot.data,
                      );
                    }),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BookTextField(
                        controller: _firstPubYearCtrl,
                        hint: LocaleKeys.first_published.tr(),
                        icon: FontAwesomeIcons.clockRotateLeft.data,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          // allow optional leading '-' for BCE years
                          FilteringTextInputFormatter.allow(
                              RegExp(r'^-?\d{0,4}')),
                        ],
                        maxLength: 5,
                        padding: const EdgeInsets.fromLTRB(10, 0, 5, 0),
                      ),
                    ),
                    Expanded(
                      child: BookTextField(
                        controller: _pubYearCtrl,
                        hint: LocaleKeys.enter_publication_year.tr(),
                        icon: FontAwesomeIcons.solidCalendar.data,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          // allow optional leading '-' for BCE years
                          FilteringTextInputFormatter.allow(
                              RegExp(r'^-?\d{0,4}')),
                        ],
                        // allow space for a leading '-' (e.g. -500)
                        maxLength: 5,
                        padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                BookTextField(
                  controller: _descriptionCtrl,
                  hint: LocaleKeys.enter_description.tr(),
                  icon: FontAwesomeIcons.solidKeyboard.data,
                  keyboardType: TextInputType.multiline,
                  maxLength: Constants.maxLongTextLength,
                  hideCounter: false,
                  maxLines: 15,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BookTextField(
                        controller: _isbnCtrl,
                        hint: LocaleKeys.isbn.tr(),
                        icon: FontAwesomeIcons.i.data,
                        textCapitalization: TextCapitalization.characters,
                        keyboardType: TextInputType.text,
                        maxLength: 20,
                      ),
                    ),
                    Opacity(
                      opacity:
                          (Platform.isAndroid || Platform.isIOS) ? 1.0 : 0.5,
                      child: InkWell(
                        customBorder: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(cornerRadius),
                        ),
                        onTap: () async {
                          if (!(Platform.isAndroid || Platform.isIOS)) {
                            errorSnackBar(LocaleKeys
                                .action_not_supported_on_platform_error
                                .tr());
                            return;
                          }

                          final isbn = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const BarcodeScannerScreen(),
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
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceVariant
                                .withOpacity(0.5),
                          ),
                          child: Icon(
                            FontAwesomeIcons.barcode.data,
                            size: 28,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BookTextField(
                        controller: _olWorkIdCtrl,
                        hint: LocaleKeys.ol_work_id.tr(),
                        icon: FontAwesomeIcons.layerGroup.data,
                        keyboardType: TextInputType.text,
                        maxLength: 20,
                        textCapitalization: TextCapitalization.characters,
                        padding: const EdgeInsets.fromLTRB(10, 0, 5, 0),
                      ),
                    ),
                    Expanded(
                      child: BookTextField(
                        controller: _olEditionIdCtrl,
                        hint: LocaleKeys.ol_edition_id.tr(),
                        icon: FontAwesomeIcons.o.data,
                        keyboardType: TextInputType.text,
                        maxLength: 20,
                        textCapitalization: TextCapitalization.characters,
                        padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StreamBuilder<List<String>>(
                  stream: bookCubit.tags,
                  builder: (context, AsyncSnapshot<List<String>?> snapshot) {
                    return TagsField(
                      controller: _tagsCtrl,
                      hint: LocaleKeys.enter_tags.tr(),
                      icon: FontAwesomeIcons.tags.data,
                      keyboardType: TextInputType.text,
                      maxLength: Constants.maxTagLength,
                      onSubmitted: (_) => _addNewTag(),
                      onEditingComplete: () {},
                      unselectTag: (tag) => _unselectTag(tag),
                      allTags: snapshot.data,
                    );
                  },
                ),
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Divider(),
                ),
                BookTextField(
                  controller: _myReviewCtrl,
                  hint: LocaleKeys.my_review.tr(),
                  icon: FontAwesomeIcons.solidKeyboard.data,
                  keyboardType: TextInputType.multiline,
                  maxLength: Constants.maxLongTextLength,
                  hideCounter: false,
                  maxLines: 15,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 10),
                BookTextField(
                  controller: _notesCtrl,
                  hint: LocaleKeys.notes.tr(),
                  icon: FontAwesomeIcons.noteSticky.data,
                  keyboardType: TextInputType.multiline,
                  maxLength: Constants.maxLongTextLength,
                  hideCounter: false,
                  maxLines: 15,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 30),
                Row(
                  children: [
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: FilledButton.tonal(
                        onPressed: () => Navigator.pop(context),
                        style: ButtonStyle(
                          shape:
                              MaterialStateProperty.all(RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(cornerRadius),
                          )),
                        ),
                        child: Center(child: Text(LocaleKeys.cancel.tr())),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 19,
                      child: BlocBuilder<EditBookCubit, Book>(
                        builder: (context, state) {
                          return FilledButton(
                            onPressed: (state.id != null)
                                ? () => _updateBook(state)
                                : () => _saveNewBook(state),
                            style: ButtonStyle(
                              shape: MaterialStateProperty.all(
                                  RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(cornerRadius),
                              )),
                            ),
                            child: Center(child: Text(LocaleKeys.save.tr())),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                ),
                const SizedBox(height: 50.0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Padding _buildAddNewReadingButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: FilledButton.tonal(
        onPressed: () {
          context.read<EditBookCubit>().addNewReading(Reading());
        },
        style: ButtonStyle(
          shape: MaterialStateProperty.all(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cornerRadius),
          )),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add),
            const SizedBox(width: 10),
            Text(LocaleKeys.add_additional_reading_time.tr()),
          ],
        ),
      ),
    );
  }
}
