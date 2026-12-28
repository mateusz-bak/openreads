import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/motion/spark_burst.dart';

class BookRatingBar extends StatelessWidget {
  const BookRatingBar({
    super.key,
    required this.animDuration,
  });

  final Duration animDuration;

  static const double _starSize = 32;
  static const double _starPadding = 8;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) => p.status != c.status || p.rating != c.rating,
      builder: (context, state) {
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
          child: state.status == BookStatus.read
              ? Padding(
                  key: const ValueKey('rating'),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(cornerRadius),
                    ),
                    child: _buildRow(context, state),
                  ),
                )
              : const SizedBox(width: double.infinity),
        );
      },
    );
  }

  Widget _buildRow(BuildContext context, Book state) {
    final label = _buildLabel(context);
    final stars = _buildStars(context, state);
    final starsWidth = 5 * (_starSize + 2 * _starPadding);
    final labelWidth = MediaQuery.textScalerOf(context).scale(96);

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth - 20 - starsWidth < labelWidth) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [label, stars],
          ),
        );
      }

      return Container(
        constraints: const BoxConstraints(minHeight: Constants.formHeight),
        padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
        child: Row(
          children: [
            Expanded(child: label),
            stars,
          ],
        ),
      );
    });
  }

  Widget _buildLabel(BuildContext context) {
    return Text(
      LocaleKeys.your_rating.tr(),
      style: TextStyle(
        fontSize: 14,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _buildStars(BuildContext context, Book state) {
    final color = Theme.of(context).colorScheme.primary;
    BuildContext? fifthStarContext;

    // an empty box over the 5th star, so the sparks start from it
    return Stack(
      children: [
        // dragging to the far left sets 0
        RatingBar(
          initialRating: (state.rating == null) ? 0.0 : state.rating! / 10,
          allowHalfRating: true,
          glow: false,
          itemSize: _starSize,
          itemPadding: const EdgeInsets.all(_starPadding),
          ratingWidget: RatingWidget(
            full: Icon(Icons.star_rounded, color: color),
            half: Icon(Icons.star_half_rounded, color: color),
            empty: Icon(Icons.star_border_rounded, color: color),
          ),
          onRatingUpdate: (rating) {
            FocusManager.instance.primaryFocus?.unfocus();

            if (rating == 5 && state.rating != 50) {
              launchSparkBurst(fifthStarContext ?? context);
            }

            context.read<EditBookCubit>().setRating(rating);
          },
        ),
        PositionedDirectional(
          end: 0,
          top: 0,
          bottom: 0,
          width: _starSize + 2 * _starPadding,
          child: IgnorePointer(
            child: Builder(builder: (context) {
              fifthStarContext = context;
              return const SizedBox.expand();
            }),
          ),
        ),
      ],
    );
  }
}
