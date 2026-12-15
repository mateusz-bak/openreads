import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/yearly_challenge.dart';
import 'package:openreads/ui/common/motion/spark_burst.dart';

class FinishBookSheet extends StatefulWidget {
  const FinishBookSheet({
    super.key,
    required this.book,
    required this.year,
    required this.finishedBooks,
    required this.finishedPages,
    this.challenge,
  });

  final Book book;
  final int year;
  final int finishedBooks;
  final int finishedPages;
  final YearlyChallenge? challenge;

  @override
  State<FinishBookSheet> createState() => _FinishBookSheetState();
}

class _FinishBookSheetState extends State<FinishBookSheet> {
  static const double coverHeight = 120;

  final _ratingBarKey = GlobalKey();

  int? _rating;

  void _onRatingUpdate(double newRating) {
    final rating = (newRating * 10).toInt();
    if (rating == _rating) return;

    _rating = rating;
    HapticFeedback.selectionClick();

    final ratingBarContext = _ratingBarKey.currentContext;
    if (rating == 50 && ratingBarContext != null) {
      launchSparkBurst(ratingBarContext);
    }
  }

  String _generateReadingSummary() {
    final pages = widget.book.pages;
    final reading = widget.book.readings.first;

    String? readingTime;
    if (reading.customReadingTime != null) {
      readingTime = reading.customReadingTime.toString();
    } else if (reading.startDate != null && reading.finishDate != null) {
      final diff = reading.finishDate!.difference(reading.startDate!).inDays;
      readingTime = LocaleKeys.day.plural(diff + 1).tr();
    }

    return [
      if (pages != null) '$pages ${LocaleKeys.pages_lowercase.tr()}',
      if (readingTime != null) readingTime,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!Platform.isIOS) _buildDragHandle(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: _buildRatingStep(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDragHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        height: 5,
        width: 40,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurfaceVariant.withAlpha(102),
          borderRadius: BorderRadius.circular(50),
        ),
      ),
    );
  }

  Widget _buildRatingStep() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeader(),
        const SizedBox(height: 25),
        Text(
          LocaleKeys.rate_book.tr(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        _buildRatingBar(),
        const SizedBox(height: 25),
        _buildButtons(),
      ],
    );
  }

  Widget _buildHeader() {
    final coverFile = widget.book.getCoverFile();
    final summary = _generateReadingSummary();

    return Row(
      children: [
        if (coverFile != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              coverFile,
              height: coverHeight,
              width: coverHeight * 2 / 3,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 15),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                LocaleKeys.book_status_finished.tr(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(summary, style: const TextStyle(fontSize: 14)),
              ],
              const SizedBox(height: 5),
              _buildYearProgress(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildYearProgress() {
    // targets of 0 can come from old backups and mean no goal
    final booksTarget = widget.challenge?.books ?? 0;
    final pagesTarget = widget.challenge?.pages ?? 0;

    if (booksTarget > 0) {
      return _buildGoal(
        value: widget.finishedBooks,
        previousValue: widget.finishedBooks - 1,
        target: booksTarget,
        unit: LocaleKeys.books_lowercase.tr(),
      );
    }

    if (pagesTarget > 0) {
      return _buildGoal(
        value: widget.finishedPages,
        previousValue: widget.finishedPages - (widget.book.pages ?? 0),
        target: pagesTarget,
        unit: LocaleKeys.pages_lowercase.tr(),
      );
    }

    return Text(
      '${LocaleKeys.finished_books.tr()} ${widget.year}: '
      '${widget.finishedBooks}',
      style: const TextStyle(fontSize: 14),
    );
  }

  Widget _buildGoal({
    required int value,
    required int previousValue,
    required int target,
    required String unit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$value / $target $unit', style: const TextStyle(fontSize: 14)),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: (previousValue / target).clamp(0.0, 1.0),
            end: (value / target).clamp(0.0, 1.0),
          ),
          duration: context.motion(Durations.extralong4),
          curve: AppMotion.standard,
          builder: (context, progress, _) => LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            borderRadius: BorderRadius.circular(cornerRadius),
          ),
        ),
      ],
    );
  }

  Widget _buildRatingBar() {
    return SizedBox(
      key: _ratingBarKey,
      child: RatingBar.builder(
        initialRating: 0,
        allowHalfRating: true,
        updateOnDrag: true,
        glow: false,
        itemSize: 50,
        unratedColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        itemBuilder: (context, _) => Icon(
          Icons.star_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        onRatingUpdate: _onRatingUpdate,
      ),
    );
  }

  Widget _buildButtons() {
    final buttonStyle = FilledButton.styleFrom(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
    );

    return Row(
      children: [
        Expanded(
          child: FilledButton.tonal(
            style: buttonStyle,
            onPressed: () => Navigator.of(context).pop(),
            child: Text(LocaleKeys.skip.tr()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            style: buttonStyle,
            onPressed: () => Navigator.of(context).pop(_rating),
            child: Text(LocaleKeys.save.tr()),
          ),
        ),
      ],
    );
  }
}
