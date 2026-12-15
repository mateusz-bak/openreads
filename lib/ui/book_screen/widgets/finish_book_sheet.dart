import 'dart:io';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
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
    required this.nextBooks,
    required this.onRatingSaved,
    this.challenge,
  });

  final Book book;
  final int year;
  final int finishedBooks;
  final int finishedPages;
  final List<Book> nextBooks;
  final ValueChanged<int?> onRatingSaved;
  final YearlyChallenge? challenge;

  @override
  State<FinishBookSheet> createState() => _FinishBookSheetState();
}

class _FinishBookSheetState extends State<FinishBookSheet>
    with TickerProviderStateMixin {
  static const double coverHeight = 120;
  static const int starsCount = 5;
  static const double starSize = 50;

  final _ratingBarKey = GlobalKey();

  late final AnimationController _gatherController;
  late final AnimationController _booksController;

  int? _rating;
  bool _isLeavingRating = false;
  bool _showNextBooks = false;
  Book? _pickedBook;

  // minus moves to the right in right to left languages
  int get _direction =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  void _saveRating() {
    widget.onRatingSaved(_rating);
    _goToNextBooks(withSparks: _rating != null);
  }

  Future<void> _goToNextBooks({bool withSparks = false}) async {
    if (widget.nextBooks.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    if (context.reduceMotion) {
      _booksController.value = 1;
      setState(() => _showNextBooks = true);
      return;
    }

    setState(() => _isLeavingRating = true);
    await _gatherController.forward();
    if (!mounted) return;

    final ratingBarContext = _ratingBarKey.currentContext;
    if (withSparks && ratingBarContext != null && ratingBarContext.mounted) {
      HapticFeedback.mediumImpact();
      launchSparkBurst(ratingBarContext);
    }

    setState(() => _showNextBooks = true);
    _booksController.forward();
  }

  Future<void> _pickBook(Book book) async {
    if (_pickedBook != null) return;

    HapticFeedback.selectionClick();
    setState(() => _pickedBook = book);
    await Future.delayed(context.motion(AppMotion.medium));

    // the sheet could be closed in the meantime
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).pop(book);
  }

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

    if (pages == null) return readingTime ?? '';

    final pagesText = '$pages ${LocaleKeys.pages_lowercase.tr()}';

    return readingTime != null ? '$pagesText ($readingTime)' : pagesText;
  }

  @override
  void initState() {
    super.initState();

    _gatherController = AnimationController(
      vsync: this,
      duration: Durations.medium3,
    );
    _booksController = AnimationController(
      vsync: this,
      duration: Durations.extralong4,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // covers would blink if they were loaded during the animation
    for (final book in widget.nextBooks) {
      final coverFile = book.getCoverFile();
      if (coverFile != null) precacheImage(FileImage(coverFile), context);
    }
  }

  @override
  void dispose() {
    _gatherController.dispose();
    _booksController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _showNextBooks ? _buildNextBooksStep() : _buildRatingStep();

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
                // AnimatedSize throws when its duration is zero
                child: context.reduceMotion
                    ? step
                    : AnimatedSize(
                        duration: AppMotion.long,
                        curve: AppMotion.standard,
                        alignment: Alignment.topCenter,
                        child: step,
                      ),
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
    return IgnorePointer(
      ignoring: _isLeavingRating,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildFadeOut(
            Column(
              children: [
                _buildHeader(),
                const SizedBox(height: 25),
                Text(
                  LocaleKeys.rate_book.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            key: _ratingBarKey,
            child:
                _isLeavingRating ? _buildGatheringStars() : _buildRatingBar(),
          ),
          const SizedBox(height: 25),
          _buildFadeOut(_buildButtons()),
        ],
      ),
    );
  }

  Widget _buildFadeOut(Widget child) {
    return FadeTransition(
      opacity: _gatherController.drive(
        Tween<double>(begin: 1, end: 0).chain(
          CurveTween(curve: const Interval(0, 0.6)),
        ),
      ),
      child: child,
    );
  }

  // looks the same as the rating bar, but every star can move on its own
  Widget _buildGatheringStars() {
    return AnimatedBuilder(
      animation: _gatherController,
      builder: (context, _) {
        final progress = Easing.standardAccelerate.transform(
          _gatherController.value,
        );

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < starsCount; i++)
              Transform.translate(
                offset: Offset(
                  (starsCount ~/ 2 - i) * starSize * progress * _direction,
                  0,
                ),
                child: Transform.rotate(
                  angle: pi * progress,
                  child: Transform.scale(
                    scale: 1 - 0.7 * progress,
                    child: _buildStar(((_rating ?? 0) / 10 - i).clamp(0, 1)),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildStar(double fill) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Icon(
          Icons.star_rounded,
          size: starSize,
          color: colorScheme.surfaceContainerHighest,
        ),
        ClipRect(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: fill,
            heightFactor: 1,
            child: Icon(
              Icons.star_rounded,
              size: starSize,
              color: colorScheme.primary,
            ),
          ),
        ),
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
    return RatingBar.builder(
      initialRating: 0,
      allowHalfRating: true,
      updateOnDrag: true,
      glow: false,
      itemCount: starsCount,
      itemSize: starSize,
      unratedColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      itemBuilder: (context, _) => Icon(
        Icons.star_rounded,
        color: Theme.of(context).colorScheme.primary,
      ),
      onRatingUpdate: _onRatingUpdate,
    );
  }

  Widget _buildButtons() {
    return Row(
      children: [
        Expanded(child: _buildSkipButton(_goToNextBooks)),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(cornerRadius),
              ),
            ),
            onPressed: _saveRating,
            child: Text(LocaleKeys.save.tr()),
          ),
        ),
      ],
    );
  }

  Widget _buildSkipButton(VoidCallback onPressed) {
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
      ),
      onPressed: onPressed,
      child: Text(LocaleKeys.skip.tr()),
    );
  }

  Widget _buildNextBooksStep() {
    return IgnorePointer(
      ignoring: _pickedBook != null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFadeIn(
            begin: 0.4,
            child: Text(
              LocaleKeys.what_to_read_next.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.nextBooks.length; i++)
                Flexible(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: _buildFlyingBook(i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _buildFadeIn(
            begin: 0.6,
            child: _buildSkipButton(() => Navigator.of(context).pop()),
          ),
        ],
      ),
    );
  }

  Widget _buildFadeIn({required double begin, required Widget child}) {
    return FadeTransition(
      opacity: _booksController.drive(
        CurveTween(curve: Interval(begin, begin + 0.3)),
      ),
      child: child,
    );
  }

  // flies out of the place where the stars gathered
  Widget _buildFlyingBook(int index) {
    final book = widget.nextBooks[index];
    final fromCenter = index - (widget.nextBooks.length - 1) / 2;
    final interval = Interval(index * 0.08, 0.7 + index * 0.08);

    return AnimatedBuilder(
      animation: _booksController,
      builder: (context, child) {
        final time = interval.transform(_booksController.value);
        final progress = Curves.easeOutBack.transform(time);

        return Opacity(
          opacity: (time * 6).clamp(0, 1),
          child: FractionalTranslation(
            translation: Offset(
              -fromCenter * _direction * (1 - progress),
              0.35 * (1 - progress),
            ),
            child: Transform.rotate(
              angle: fromCenter * (1 - progress),
              child: Transform.scale(
                scale: 0.05 + 0.95 * progress,
                child: child,
              ),
            ),
          ),
        );
      },
      child: _buildPickableBook(book, fromCenter),
    );
  }

  // the picked book jumps to the center and the others fall
  Widget _buildPickableBook(Book book, double fromCenter) {
    final isPicked = _pickedBook == book;
    final isFalling = _pickedBook != null && !isPicked;
    final duration = context.motion(AppMotion.medium);

    return AnimatedSlide(
      offset: Offset(
        isPicked ? -fromCenter * _direction : 0,
        isFalling ? 0.5 : 0,
      ),
      duration: duration,
      curve: isFalling ? Easing.standardAccelerate : Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: isFalling ? 0 : 1,
        duration: duration,
        child: AnimatedScale(
          scale: isPicked ? 1.1 : 1,
          duration: duration,
          curve: Curves.easeOutBack,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: _buildNextBook(book),
          ),
        ),
      ),
    );
  }

  Widget _buildNextBook(Book book) {
    final coverFile = book.getCoverFile();

    return AspectRatio(
      aspectRatio: 2 / 3,
      child: Material(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (coverFile != null)
              Image.file(
                coverFile,
                fit: BoxFit.cover,
                semanticLabel: book.title,
              )
            else
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  book.title,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => _pickBook(book),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
