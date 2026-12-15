import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/common/motion/press_scale.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/logic/cubit/display_cubit.dart';
import 'package:openreads/model/book.dart';

class BookCardGridDetailed extends StatefulWidget {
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
  State<BookCardGridDetailed> createState() => _BookCardGridDetailedState();
}

class _BookCardGridDetailedState extends State<BookCardGridDetailed> {
  // set when this card opened the book page, its title then waits for the
  // cover to land back before showing again
  bool _opened = false;

  void _onPressed() {
    setState(() => _opened = true);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final coverFile = widget.book.getCoverFile();

    return BlocBuilder<DisplayCubit, DisplayState>(
      builder: (context, state) {
        if (!state.showTitleOverCover) {
          return _buildCardWithTitleBelow(context, coverFile);
        }

        return _buildCardWithTitleOver(context, coverFile);
      },
    );
  }

  Widget _buildCardWithTitleOver(
    BuildContext context,
    File? coverFile,
  ) {
    return PressScale(
      builder: (context, onHighlightChanged) => Card.filled(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: _onPressed,
            onLongPress: widget.onLongPressed,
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
        onTap: _onPressed,
        onLongPress: widget.onLongPressed,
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
              widget.book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              widget.book.author,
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
      tag: widget.heroTag,
      transitionOnUserGestures: true,
      flightShuttleBuilder: buildCoverHeroFlight,
      child: Image.file(
        file,
        fit: BoxFit.cover,
        frameBuilder: (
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
    final secondaryAnimation = ModalRoute.of(context)?.secondaryAnimation;
    if (!_opened || secondaryAnimation == null) {
      return _buildPill(context, 1);
    }

    // the flying cover is drawn over the title, so the title hides while
    // the book page is open and fades in once the cover has landed
    return AnimatedBuilder(
      animation: secondaryAnimation,
      builder: (context, child) {
        return TweenAnimationBuilder<double>(
          tween: Tween(end: secondaryAnimation.value == 0 ? 1 : 0),
          duration: context.motion(AppMotion.short),
          curve: AppMotion.standard,
          // back on the list, other book pages leave this title alone
          onEnd: () {
            if (secondaryAnimation.value == 0 && mounted) {
              setState(() => _opened = false);
            }
          },
          builder: (context, visibility, child) {
            return _buildPill(context, visibility);
          },
        );
      },
    );
  }

  Widget _buildPill(BuildContext context, double visibility) {
    final colorScheme = Theme.of(context).colorScheme;
    final onSurface = colorScheme.onSurface;

    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh.withAlpha(
              (235 * visibility).round(),
            ),
            borderRadius: BorderRadius.circular(cornerRadius),
          ),
          child: _buildTitleAndAuthor(
            titleColor: onSurface.withAlpha((255 * visibility).round()),
            authorColor: onSurface.withAlpha((180 * visibility).round()),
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
          widget.book.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: titleColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          widget.book.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: authorColor, fontSize: 10),
        ),
      ],
    );
  }
}
