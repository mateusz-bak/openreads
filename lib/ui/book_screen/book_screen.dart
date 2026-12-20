import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/bloc/challenge_bloc/challenge_bloc.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/yearly_challenge.dart';
import 'package:openreads/ui/book_screen/widgets/widgets.dart';
import 'package:openreads/ui/similiar_books_screen/similiar_books_screen.dart';

class BookScreen extends StatelessWidget {
  const BookScreen({
    super.key,
    required this.heroTag,
  });

  final String heroTag;

  _onLikeTap(BuildContext context, Book book) {
    book = book.copyWith(favourite: !book.favourite == true);

    bookCubit.updateBook(book);
    context.read<CurrentBookCubit>().setBook(book);
  }

  IconData? _decideStatusIcon(BookStatus? status) {
    if (status == BookStatus.read) {
      return Icons.done;
    } else if (status == BookStatus.inProgress) {
      return Icons.autorenew;
    } else if (status == BookStatus.forLater) {
      return Icons.timelapse;
    } else if (status == BookStatus.unfinished) {
      return Icons.not_interested;
    } else {
      return null;
    }
  }

  String _decideStatusText(BookStatus? status, BuildContext context) {
    if (status == BookStatus.read) {
      return LocaleKeys.book_status_finished.tr();
    } else if (status == BookStatus.inProgress) {
      return LocaleKeys.book_status_in_progress.tr();
    } else if (status == BookStatus.forLater) {
      return LocaleKeys.book_status_for_later.tr();
    } else if (status == BookStatus.unfinished) {
      return LocaleKeys.book_status_unfinished.tr();
    } else {
      return '';
    }
  }

  String? _decideChangeStatusText(BookStatus? status, BuildContext context) {
    if (status == BookStatus.inProgress) {
      return LocaleKeys.finish_reading.tr();
    } else if (status == BookStatus.forLater) {
      return LocaleKeys.start_reading.tr();
    } else if (status == BookStatus.unfinished) {
      return LocaleKeys.start_reading.tr();
    } else {
      return null;
    }
  }

  YearlyChallenge? _getChallenge(BuildContext context, int year) {
    final state = context.read<ChallengeBloc>().state;
    if (state is! SetChallengeState || state.yearlyChallenges == null) {
      return null;
    }

    for (final challengeJson in state.yearlyChallenges!.split('|||||')) {
      final challenge = YearlyChallenge.fromJSON(jsonDecode(challengeJson));
      if (challenge.year == year) return challenge;
    }

    return null;
  }

  Future<Book?> _showFinishBookSheet(
    BuildContext context, {
    required Book finishedBook,
    required int year,
    required ValueChanged<int?> onRatingSaved,
  }) async {
    final books = [...await bookCubit.finishedBooks.first, finishedBook];
    final booksForLater = [...await bookCubit.toReadBooks.first]..shuffle();
    if (!context.mounted) return null;

    var finishedBooks = 0;
    var finishedPages = 0;
    for (final book in books) {
      for (final reading in book.readings) {
        if (reading.finishDate?.year != year) continue;

        finishedBooks += 1;
        finishedPages += book.pages ?? 0;
      }
    }

    final sheet = FinishBookSheet(
      book: finishedBook,
      year: year,
      finishedBooks: finishedBooks,
      finishedPages: finishedPages,
      challenge: _getChallenge(context, year),
      nextBooks: booksForLater.take(3).toList(),
      onRatingSaved: onRatingSaved,
    );

    if (Platform.isIOS) {
      return showCupertinoModalBottomSheet<Book>(
        context: context,
        expand: false,
        builder: (_) => sheet,
      );
    } else {
      return showModalBottomSheet<Book>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => sheet,
      );
    }
  }

  void _changeStatusAction(
    BuildContext context,
    BookStatus status,
    Book book,
  ) async {
    final dateNow = DateTime.now();
    final date = DateTime(dateNow.year, dateNow.month, dateNow.day);
    Book? nextBook;

    // finishing the book
    if (status == BookStatus.inProgress) {
      book = book.copyWith(
        status: BookStatus.read,
        readings: book.readings.isNotEmpty
            ? ([...book.readings]..[0] =
                book.readings[0].copyWith(finishDate: date))
            : [Reading(finishDate: date)],
      );

      int? rating;
      nextBook = await _showFinishBookSheet(
        context,
        finishedBook: book,
        year: date.year,
        onRatingSaved: (newRating) => rating = newRating,
      );

      // the cover could be downloaded when the sheet was open
      final currentBook = await bookCubit.getBook(book.id!);
      book = book.copyWith(
        rating: rating,
        hasCover: currentBook?.hasCover,
        blurHash: currentBook?.blurHash,
      );
    } else if (status == BookStatus.forLater) {
      book = book.copyWith(
        status: BookStatus.inProgress,
        readings: book.readings.isNotEmpty
            ? (book.readings..[0] = book.readings[0].copyWith(startDate: date))
            : [Reading(startDate: date)],
      );
    } else if (status == BookStatus.unfinished) {
      book = book.copyWith(
        status: BookStatus.inProgress,
        readings: book.readings.isNotEmpty
            ? (book.readings..[0] = book.readings[0].copyWith(startDate: date))
            : [Reading(startDate: date)],
      );
    }

    bookCubit.updateBook(book);

    if (!context.mounted) return;
    context.read<CurrentBookCubit>().setBook(nextBook ?? book);

    if (nextBook != null) _openNextBook(context, nextBook);
  }

  void _openNextBook(BuildContext context, Book book) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => BookScreen(heroTag: 'next_${book.id}'),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    return SelectableRegion(
      selectionControls: materialTextSelectionControls,
      focusNode: FocusNode(),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: const BookScreenAppBar(),
        body: BlocBuilder<CurrentBookCubit, Book>(
          builder: (context, state) {
            return AnimatedSwitcher(
              duration: context.motion(AppMotion.medium),
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.standard,
              child: KeyedSubtree(
                key: ValueKey(state.hasCover),
                child: _buildBody(state, mediaQuery, context),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    Book state,
    MediaQueryData mediaQuery,
    BuildContext context,
  ) {
    if (state.hasCover != true) {
      return SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(
              height: mediaQuery.padding.top + AppBar().preferredSize.height,
            ),
            _buildDetails(state, context),
          ],
        ),
      );
    }

    // body padding includes the app bar, the same as in CoverView
    final bodyMediaQuery = MediaQuery.of(context);

    return ParallaxCoverLayout(
      coverHeight:
          (bodyMediaQuery.size.height / 2.5) + bodyMediaQuery.padding.top + 20,
      cover: Align(
        alignment: Alignment.topCenter,
        child: CoverView(
          heroTag: heroTag,
          book: state,
        ),
      ),
      child: _buildDetails(state, context),
    );
  }

  Column _buildDetails(Book state, BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // title is not in a card, it continues the cover sheet
        Padding(
          padding: const EdgeInsets.fromLTRB(25, 0, 25, 15),
          child: _buildTitleDetail(state),
        ),
        _buildCard(context, _buildStatusDetail(state, context)),
        _buildCard(
          context,
          Column(
            children: [
              _buildBookFormatDetail(state),
              _buildPublisherDetail(state, context),
              _buildOriginalPublicationYearDetail(state),
              _buildPublicationYearDetail(state),
              _buildPagesDetail(state),
              _buildISBNDetail(state),
              _buildOLWorkIdDetail(state),
              _buildOLEditionIdDetail(state),
            ],
          ),
        ),
        _buildDescriptionDetail(state, context),
        _buildMyReviewDetail(state, context),
        _buildNotesDetail(state, context),
        const SizedBox(height: 10),
        _buildEditDates(state),
        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildCard(BuildContext context, Widget child) {
    return Card.filled(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: child,
      ),
    );
  }

  BookDetailDateAddedUpdated _buildEditDates(Book state) {
    return BookDetailDateAddedUpdated(
      dateAdded: state.dateAdded,
      dateModified: state.dateModified,
    );
  }

  Widget _buildNotesDetail(Book state, BuildContext context) {
    return (state.notes != null && state.notes!.isNotEmpty)
        ? _buildCard(
            context,
            BookDetailLong(
              title: LocaleKeys.notes.tr(),
              text: state.notes!,
            ),
          )
        : const SizedBox();
  }

  Widget _buildMyReviewDetail(Book state, BuildContext context) {
    return (state.myReview != null && state.myReview!.isNotEmpty)
        ? _buildCard(
            context,
            BookDetailLong(
              title: LocaleKeys.my_review.tr(),
              text: state.myReview!,
            ),
          )
        : const SizedBox();
  }

  Widget _buildDescriptionDetail(Book state, BuildContext context) {
    return (state.description != null && state.description!.isNotEmpty)
        ? _buildCard(
            context,
            BookDetailLong(
              title: LocaleKeys.description.tr(),
              text: state.description!,
            ),
          )
        : const SizedBox();
  }

  Widget _buildOLWorkIdDetail(Book state) {
    return (state.olWorkId != null)
        ? BookDetail(
            title: LocaleKeys.ol_work_id.tr(),
            text: state.olWorkId ?? "",
          )
        : const SizedBox();
  }

  Widget _buildOLEditionIdDetail(Book state) {
    return (state.olEditionId != null)
        ? BookDetail(
            title: LocaleKeys.ol_edition_id.tr(),
            text: state.olEditionId ?? "",
          )
        : const SizedBox();
  }

  Widget _buildISBNDetail(Book state) {
    return (state.isbn != null)
        ? BookDetail(
            title: LocaleKeys.isbn.tr(),
            text: (state.isbn ?? "").toString(),
          )
        : const SizedBox();
  }

  Widget _buildPagesDetail(Book state) {
    return (state.pages != null)
        ? BookDetail(
            title: LocaleKeys.pages_uppercase.tr(),
            text: (state.pages ?? "").toString(),
          )
        : const SizedBox();
  }

  Widget _buildBookFormatDetail(Book state) {
    return BookDetail(
      title: LocaleKeys.book_format.tr(),
      text: state.bookFormat == BookFormat.audiobook
          ? LocaleKeys.book_format_audiobook.tr()
          : state.bookFormat == BookFormat.ebook
              ? LocaleKeys.book_format_ebook.tr()
              : state.bookFormat == BookFormat.hardcover
                  ? LocaleKeys.book_format_hardcover.tr()
                  : LocaleKeys.book_format_paperback.tr(),
    );
  }

  Widget _buildPublisherDetail(Book state, BuildContext context) {
    return (state.publisher != null)
        ? BookDetail(
            title: LocaleKeys.publisher.tr(),
            text: state.publisher ?? "",
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SimiliarBooksScreen(
                  publisher: state.publisher,
                ),
              ),
            ),
          )
        : const SizedBox();
  }

  Widget _buildOriginalPublicationYearDetail(Book state) {
    return (state.originalPublicationYear != null)
        ? BookDetail(
            title: LocaleKeys.first_published.tr(),
            text: (state.originalPublicationYear ?? "").toString(),
          )
        : const SizedBox();
  }

  Widget _buildPublicationYearDetail(Book state) {
    return (state.publicationYear != null)
        ? BookDetail(
            title: LocaleKeys.enter_publication_year.tr(),
            text: (state.publicationYear ?? "").toString(),
          )
        : const SizedBox();
  }

  BookTitleDetail _buildTitleDetail(Book state) {
    return BookTitleDetail(
      title: state.title.toString(),
      subtitle: state.subtitle,
      author: state.author.toString(),
      publicationYear: (state.publicationYear ?? "").toString(),
      tags: state.tags?.split('|||||'),
      bookType: state.bookFormat,
    );
  }

  BookStatusDetail _buildStatusDetail(Book state, BuildContext context) {
    return BookStatusDetail(
      book: state,
      statusIcon: _decideStatusIcon(state.status),
      statusText: _decideStatusText(
        state.status,
        context,
      ),
      onLikeTap: () => _onLikeTap(context, state),
      showChangeStatus: (state.status == BookStatus.inProgress ||
          state.status == BookStatus.forLater ||
          state.status == BookStatus.unfinished),
      changeStatusText: _decideChangeStatusText(
        state.status,
        context,
      ),
      changeStatusAction: () {
        _changeStatusAction(
          context,
          state.status,
          state,
        );
      },
      showRatingAndLike: state.status == BookStatus.read,
    );
  }
}
