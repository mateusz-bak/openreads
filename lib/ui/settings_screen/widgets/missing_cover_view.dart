import 'package:flutter/material.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/motion/press_scale.dart';
import 'package:openreads/ui/common/no_cover_card.dart';

class MissingCoverView extends StatelessWidget {
  const MissingCoverView({
    super.key,
    required this.book,
    required this.heroTag,
    required this.onPressed,
  });

  final Book book;
  final String heroTag;
  final Function() onPressed;

  @override
  Widget build(BuildContext context) {
    final coverFile = book.getCoverFile();

    return PressScale(
      builder: (context, onHighlightChanged) => InkWell(
        onTap: onPressed,
        onHighlightChanged: onHighlightChanged,
        borderRadius: BorderRadius.circular(cornerRadius),
        child: coverFile != null
            ? Hero(
                tag: heroTag,
                transitionOnUserGestures: true,
                flightShuttleBuilder: buildCoverHeroFlight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(cornerRadius),
                  child: Image.file(
                    coverFile,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              )
            : NoCoverCard(title: book.title),
      ),
    );
  }
}
