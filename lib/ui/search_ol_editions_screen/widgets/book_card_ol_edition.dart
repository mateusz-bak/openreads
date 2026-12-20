import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/no_cover_card.dart';
import 'package:skeletonizer/skeletonizer.dart';

class BookCardOLEdition extends StatelessWidget {
  const BookCardOLEdition({
    super.key,
    required this.edition,
    required this.onPressed,
    this.selected = false,
    this.isSaved = false,
  });

  final OLEditionResult edition;
  final Function() onPressed;
  final bool selected;
  final bool isSaved;

  static const height = 200.0;
  static const String coverBaseUrl = 'https://covers.openlibrary.org/';

  // shown only as a skeleton
  static final placeholder = OLEditionResult(
    title: 'Placeholder title',
    covers: [1],
    publishers: ['Publisher name'],
    publishDate: '2000',
  );

  @override
  Widget build(BuildContext context) {
    final publisher = edition.publishers?.firstOrNull;
    final year = edition.year;

    // keeps the ripple visible on coloured cards
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: edition.cover != null
                    ? Skeleton.replace(
                        replacement: _buildCoverBone(),
                        child: _buildSelectionOutline(
                          context,
                          CachedNetworkImage(
                            imageUrl:
                                '${coverBaseUrl}b/id/${edition.cover}-M.jpg',
                            fadeInDuration: context.motion(AppMotion.short),
                            fadeOutDuration: context.motion(AppMotion.short),
                            placeholder: (context, url) => AppSkeletonizer(
                              zone: true,
                              child: _buildCoverBone(),
                            ),
                            errorWidget: (context, url, error) =>
                                const Icon(Icons.error),
                          ),
                        ),
                      )
                    : _buildNoCover(context),
              ),
              const SizedBox(height: 4),
              _buildDetail(context, publisher ?? ''),
              _buildDetail(context, year ?? ''),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetail(BuildContext context, String text) {
    return Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurface.withAlpha(204),
      ),
    );
  }

  // same size and place as a cover, so the grid stays even
  Widget _buildNoCover(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: _buildSelectionOutline(
          context,
          NoCoverCard(title: edition.title ?? ''),
        ),
      ),
    );
  }

  Widget _buildSelectionOutline(BuildContext context, Widget cover) {
    return Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _buildOutlinedCover(context, cover),
          if (isSaved)
            Positioned(
              top: -4,
              right: -4,
              child: _buildSavedBadge(context),
            ),
        ],
      ),
    );
  }

  Widget _buildOutlinedCover(BuildContext context, Widget cover) {
    return Container(
      foregroundDecoration: selected
          ? BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(2),
            )
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: cover,
      ),
    );
  }

  Widget _buildSavedBadge(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: LocaleKeys.in_your_library.tr(),
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: colorScheme.primary,
          shape: BoxShape.circle,
          border: Border.all(color: colorScheme.surface, width: 2),
        ),
        child: Icon(Icons.check, size: 12, color: colorScheme.onPrimary),
      ),
    );
  }

  // most covers are 2:3
  Widget _buildCoverBone() {
    return const Center(
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: Bone(
          width: double.infinity,
          height: double.infinity,
          uniRadius: 2,
        ),
      ),
    );
  }
}
