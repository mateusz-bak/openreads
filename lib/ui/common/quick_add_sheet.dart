import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/common/no_cover_card.dart';

class QuickAddSheet extends StatelessWidget {
  const QuickAddSheet({
    super.key,
    required this.coverUrl,
    required this.editionLine,
    this.isWorkSaved = false,
    required this.onAddPressed,
    required this.onEditPressed,
  });

  final String? coverUrl;
  final String editionLine;
  final bool isWorkSaved;
  final Function() onAddPressed;
  final Function() onEditPressed;

  static const double _coverWidth = 64;
  static const double _coverHeight = 96;

  static final Map<BookFormat, String> _formatKeys = {
    BookFormat.paperback: LocaleKeys.book_format_paperback,
    BookFormat.hardcover: LocaleKeys.book_format_hardcover,
    BookFormat.ebook: LocaleKeys.book_format_ebook,
    BookFormat.audiobook: LocaleKeys.book_format_audiobook,
  };

  // the book to add is in EditBookCubit
  void show(BuildContext context) {
    // prefills the reading dates for the status
    final cubit = context.read<EditBookCubit>();
    cubit.setStatus(cubit.state.status);

    if (Platform.isIOS) {
      showCupertinoModalBottomSheet(
        context: context,
        expand: false,
        builder: (_) => Material(child: this),
      );
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => this,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final animDuration = context.motion(AppMotion.medium);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context),
            const SizedBox(height: 16),
            _buildFormats(),
            const SizedBox(height: 10),
            BookStatusRow(animDuration: animDuration),
            BookRatingBar(animDuration: animDuration),
            _buildDates(context, animDuration),
            _buildButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final book = context.read<EditBookCubit>().state;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCover(book),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (editionLine.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      editionLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withAlpha(179),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover(Book book) {
    final noCover = NoCoverCard(title: book.title);

    return SizedBox(
      width: _coverWidth,
      height: _coverHeight,
      child: coverUrl == null
          ? noCover
          : ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: CachedNetworkImage(
                imageUrl: coverUrl!,
                fit: BoxFit.cover,
                errorWidget: (context, url, error) => noCover,
              ),
            ),
    );
  }

  Widget _buildFormats() {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (previous, current) =>
          previous.bookFormat != current.bookFormat,
      builder: (context, book) {
        // the column centers rows that are narrower than the sheet
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                for (final format in BookFormat.values) ...[
                  if (format != BookFormat.values.first)
                    const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(_formatKeys[format]!.tr()),
                    selected: book.bookFormat == format,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(cornerRadius),
                    ),
                    onSelected: (_) =>
                        context.read<EditBookCubit>().setBookFormat(format),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDates(BuildContext context, Duration animDuration) {
    // readings change in place, so every state rebuilds the dates
    return BlocBuilder<EditBookCubit, Book>(
      builder: (context, book) {
        return AnimatedSwitcher(
          duration: animDuration,
          switchInCurve: AppMotion.standard,
          switchOutCurve: AppMotion.standard,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SizeTransition(
              sizeFactor: animation,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
          child: book.status != BookStatus.forLater
              ? Padding(
                  key: const ValueKey('dates'),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(cornerRadius),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ReadingDates(
                        reading: book.readings.firstOrNull,
                        index: 0,
                        showFinishDate: book.status != BookStatus.inProgress,
                      ),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        );
      },
    );
  }

  Widget _buildButtons() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(cornerRadius),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 20),
      child: Row(
        children: [
          FilledButton.tonal(
            onPressed: onEditPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: shape,
            ),
            child: Text(LocaleKeys.edit_book.tr()),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: onAddPressed,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: shape,
              ),
              child: Text(
                isWorkSaved
                    ? LocaleKeys.add_edition.tr()
                    : LocaleKeys.add_book.tr(),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
