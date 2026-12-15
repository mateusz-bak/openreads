import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/common/motion/press_scale.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/logic/cubit/display_cubit.dart';
import 'package:openreads/model/book.dart';

class BookCardGridDetailed extends StatelessWidget {
  const BookCardGridDetailed({
    super.key,
    required this.book,
    required this.onPressed,
    required this.heroTag,
    required this.addBottomPadding,
    this.onLongPressed,
  });

  final Book book;
  final String heroTag;
  final bool addBottomPadding;
  final Function() onPressed;
  final Function()? onLongPressed;

  @override
  Widget build(BuildContext context) {
    final coverFile = book.getCoverFile();

    return BlocBuilder<DisplayCubit, DisplayState>(
      builder: (context, state) {
        if (!state.showTitleOverCover) {
          return _buildCardWithTitleBelow(context, coverFile);
        }

        return _buildCardWithTitleOver(context, coverFile);
      },
    );
  }

  Widget _buildCardWithTitleOver(BuildContext context, File? coverFile) {
    return PressScale(
      builder: (context, onHighlightChanged) => Card.filled(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: onPressed,
            onLongPress: onLongPressed,
            onHighlightChanged: onHighlightChanged,
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                coverFile != null
                    ? _buildCover(coverFile)
                    : _buildNoCover(context),
                _buildTitleLabel(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // no card around it, the cover stands on its own like on a shelf
  Widget _buildCardWithTitleBelow(BuildContext context, File? coverFile) {
    return PressScale(
      builder: (context, onHighlightChanged) => InkWell(
        onTap: onPressed,
        onLongPress: onLongPressed,
        onHighlightChanged: onHighlightChanged,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: coverFile != null
                    ? _buildCover(coverFile)
                    : _buildNoCover(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            Text(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurface.withAlpha(160),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(File file) {
    return Hero(
      tag: heroTag,
      transitionOnUserGestures: true,
      flightShuttleBuilder: buildCoverHeroFlight,
      child: Image.file(
        file,
        fit: BoxFit.cover,
        frameBuilder:
            (
              BuildContext context,
              Widget child,
              int? frame,
              bool wasSynchronouslyLoaded,
            ) {
              if (wasSynchronouslyLoaded) {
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
    );
  }

  Widget _buildNoCover(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.primaryContainer.withAlpha(50),
    );
  }

  Widget _buildTitleLabel(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh.withAlpha(235),
            borderRadius: BorderRadius.circular(cornerRadius),
          ),
          child: _buildTitleAndAuthor(
            titleColor: colorScheme.onSurface,
            authorColor: colorScheme.onSurface.withAlpha(180),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleAndAuthor({
    required Color titleColor,
    required Color authorColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          book.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: titleColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          book.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: authorColor, fontSize: 10),
        ),
      ],
    );
  }
}
