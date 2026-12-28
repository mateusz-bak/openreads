import 'dart:io';
import 'package:diacritic/diacritic.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/ui/common/motion/press_scale.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/bloc/rating_type_bloc/rating_type_bloc.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_finished_books_bloc.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_for_later_books_bloc.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_in_progress_books_bloc.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_state.dart';
import 'package:openreads/logic/bloc/sort_bloc/sort_unfinished_books_bloc.dart';
import 'package:openreads/logic/cubit/display_cubit.dart';
import 'package:openreads/main.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/similiar_books_screen/similiar_books_screen.dart';

class BookCardList extends StatelessWidget {
  const BookCardList({
    super.key,
    required this.book,
    required this.onPressed,
    required this.heroTag,
    required this.addBottomPadding,
    this.onLongPressed,
    this.cardColor,
    this.selectedTag,
  });

  final Book book;
  final String heroTag;
  final bool addBottomPadding;
  final Function() onPressed;
  final Function()? onLongPressed;
  final Color? cardColor;
  final String? selectedTag;

  Widget _buildSortAttribute() {
    return BlocBuilder<DisplayCubit, DisplayState>(
      builder: (context, state) {
        if (!state.sortAttributesOnList) return const SizedBox();

        switch (book.status) {
          case BookStatus.read:
            return BlocBuilder<SortFinishedBooksBloc, SortState>(
              builder: (_, state) => _buildSortAttributeContent(state.sortType),
            );
          case BookStatus.inProgress:
            return BlocBuilder<SortInProgressBooksBloc, SortState>(
              builder: (_, state) => _buildSortAttributeContent(state.sortType),
            );
          case BookStatus.forLater:
            return BlocBuilder<SortForLaterBooksBloc, SortState>(
              builder: (_, state) => _buildSortAttributeContent(state.sortType),
            );
          case BookStatus.unfinished:
            return BlocBuilder<SortUnfinishedBooksBloc, SortState>(
              builder: (_, state) => _buildSortAttributeContent(state.sortType),
            );
        }
      },
    );
  }

  Widget _buildSortAttributeContent(SortType sortType) {
    if (sortType == SortType.byPages) {
      return (book.pages != null) ? _buildPagesAttribute() : const SizedBox();
    } else if (sortType == SortType.byStartDate) {
      final latestStartDate = getLatestStartDate(book);

      return (latestStartDate != null)
          ? _buildDateAttribute(
              latestStartDate,
              LocaleKeys.started_on_date.tr(),
              false,
            )
          : const SizedBox();
    } else if (sortType == SortType.byFinishDate) {
      final latestFinishDate = getLatestFinishDate(book);

      return (latestFinishDate != null)
          ? _buildDateAttribute(
              latestFinishDate,
              LocaleKeys.finished_on_date.tr(),
              false,
            )
          : const SizedBox();
    } else if (sortType == SortType.byDateAdded) {
      return _buildDateAttribute(
        book.dateAdded,
        LocaleKeys.added_on.tr(),
        true,
      );
    } else if (sortType == SortType.byDateModified) {
      return _buildDateAttribute(
        book.dateModified,
        LocaleKeys.modified_on.tr(),
        true,
      );
    } else if (sortType == SortType.byPublicationYear) {
      return (book.originalPublicationYear != null)
          ? _buildPublicationYearAttribute()
          : const SizedBox();
    }

    return const SizedBox();
  }

  Text _buildPagesAttribute() =>
      Text('${book.pages} ${LocaleKeys.pages_lowercase.tr()}');

  Column _buildPublicationYearAttribute() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          LocaleKeys.first_published.tr(),
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 12),
        ),
        Text(
          book.originalPublicationYear.toString(),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Column _buildDateAttribute(
    DateTime date,
    String label,
    bool includeTime,
  ) {
    const timeTextStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.bold,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 12),
        ),
        includeTime
            ? Text(
                '${dateFormat.format(date)} ${date.hour}:${date.minute.toString().padLeft(2, '0')}',
                textAlign: TextAlign.end,
                style: timeTextStyle,
              )
            : Text(
                dateFormat.format(date),
                textAlign: TextAlign.end,
                style: timeTextStyle,
              ),
      ],
    );
  }

  Widget _buildTags(BuildContext context) {
    return BlocBuilder<DisplayCubit, DisplayState>(
      builder: (_, state) {
        switch (book.status) {
          case BookStatus.read:
            return _buildTagsContent(state.tagsOnList, context);
          case BookStatus.inProgress:
            return _buildTagsContent(state.tagsOnList, context);
          case BookStatus.forLater:
            return _buildTagsContent(state.tagsOnList, context);
          case BookStatus.unfinished:
            return _buildTagsContent(state.tagsOnList, context);
        }
      },
    );
  }

  Widget _buildTagsContent(bool displayTags, BuildContext context) {
    if (displayTags) {
      return (book.tags == null)
          ? const SizedBox()
          : Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    children: _generateTagChips(context: context),
                  ),
                ),
              ],
            );
    }

    return const SizedBox();
  }

  Widget _buildTagChip({
    required String tag,
    required BuildContext context,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: FilterChip(
        padding: const EdgeInsets.all(5),
        selected: tag == selectedTag,
        showCheckmark: false,
        label: Text(
          tag,
          style: const TextStyle(fontSize: 12),
        ),
        onSelected: (_) {
          if (tag == selectedTag) return;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SimiliarBooksScreen(
                tag: tag,
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _generateTagChips({required BuildContext context}) {
    final chips = List<Widget>.empty(growable: true);

    if (book.tags == null) {
      return [];
    }

    final tags = book.tags!.split('|||||');

    tags.sort((a, b) => removeDiacritics(a.toLowerCase())
        .compareTo(removeDiacritics(b.toLowerCase())));

    for (var tag in tags) {
      chips.add(_buildTagChip(
        tag: tag,
        context: context,
      ));
    }

    return chips;
  }

  @override
  Widget build(BuildContext context) {
    final coverFile = book.getCoverFile();

    return Padding(
      padding: EdgeInsets.fromLTRB(5, 0, 5, addBottomPadding ? 90 : 5),
      child: PressScale(
        builder: (context, onHighlightChanged) => Card.filled(
          color: cardColor,
          child: InkWell(
            onTap: onPressed,
            onLongPress: onLongPressed,
            onHighlightChanged: onHighlightChanged,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCover(coverFile),
                  SizedBox(width: (coverFile != null) ? 15 : 0),
                  _buildDetails(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Expanded _buildDetails(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  book.title,
                  softWrap: true,
                  overflow: TextOverflow.clip,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              book.favourite
                  ? Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: FaIcon(
                        FontAwesomeIcons.solidHeart,
                        size: 15,
                        color: Theme.of(context).colorScheme.primaryContainer,
                      ),
                    )
                  : const SizedBox(),
              const SizedBox(width: 10),
              _buildBookFormatIcon(context),
            ],
          ),
          book.subtitle != null && book.subtitle!.isNotEmpty
              ? Text(
                  book.subtitle!,
                  softWrap: true,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        Theme.of(context).colorScheme.onSurface.withAlpha(180),
                  ),
                )
              : const SizedBox(),
          Text(
            book.author,
            softWrap: true,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
          (book.publisher != null || book.publicationYear != null)
              ? Text(
                  '${book.publisher ?? ''}${book.publisher != null && book.publicationYear != null ? ', ' : ''}${book.publicationYear ?? ''}',
                  softWrap: true,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.6),
                    letterSpacing: 0.05,
                  ),
                )
              : const SizedBox(),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              book.status == BookStatus.read
                  ? _buildRating(context)
                  : const SizedBox(),
              const SizedBox(width: 10),
              Flexible(child: _buildSortAttribute()),
            ],
          ),
          _buildTags(context),
        ],
      ),
    );
  }

  Widget _buildBookFormatIcon(BuildContext context) {
    return BlocBuilder<DisplayCubit, DisplayState>(builder: (context, state) {
      if (!state.bookFormatOnList) return const SizedBox();

      return FaIcon(
        book.bookFormat == BookFormat.audiobook
            ? FontAwesomeIcons.headphones
            : book.bookFormat == BookFormat.ebook
                ? FontAwesomeIcons.tabletScreenButton
                : FontAwesomeIcons.bookOpen,
        size: 15,
        color: Theme.of(context).colorScheme.primaryContainer,
      );
    });
  }

  SizedBox _buildCover(File? coverFile) {
    const coverWidth = 85.0;
    const coverHeight = coverWidth * 1.5;

    return SizedBox(
      width: (coverFile != null) ? coverWidth : 0,
      height: coverHeight,
      child: (coverFile != null)
          ? Hero(
              tag: heroTag,
              transitionOnUserGestures: true,
              flightShuttleBuilder: buildCoverHeroFlight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Image.file(
                  coverFile,
                  width: coverWidth,
                  height: coverHeight,
                  fit: BoxFit.cover,
                  frameBuilder: (
                    BuildContext context,
                    Widget child,
                    int? frame,
                    bool wasSynchronouslyLoaded,
                  ) {
                    // no fade in a skeleton, the bone needs the full opacity
                    if (wasSynchronouslyLoaded ||
                        (Skeletonizer.maybeOf(context)?.enabled ?? false)) {
                      return child;
                    }
                    return AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: context.motion(AppMotion.medium),
                      curve: AppMotion.enter,
                      child: child,
                    );
                  },
                ),
              ),
            )
          : const SizedBox(),
    );
  }

  Widget _buildRating(BuildContext context) {
    return BlocBuilder<RatingTypeBloc, RatingTypeState>(
      builder: (context, state) {
        if (state is RatingTypeBar) {
          return RatingBar.builder(
            initialRating: (book.rating == null) ? 0 : (book.rating! / 10),
            allowHalfRating: true,
            unratedColor: Theme.of(context).colorScheme.surfaceContainerLow,
            glow: false,
            glowRadius: 1,
            itemSize: 18,
            ignoreGestures: true,
            itemPadding: const EdgeInsets.only(right: 3),
            itemBuilder: (context, _) => FaIcon(
              FontAwesomeIcons.solidStar,
              color: Theme.of(context).colorScheme.primaryContainer,
            ),
            onRatingUpdate: (_) {},
          );
        } else {
          return Row(
            children: [
              Text(
                (book.rating == null) ? '0' : '${(book.rating! / 10)}',
              ),
              const SizedBox(width: 5),
              FaIcon(
                FontAwesomeIcons.solidStar,
                color: Theme.of(context).colorScheme.primaryContainer,
                size: 14,
              ),
            ],
          );
        }
      },
    );
  }
}
