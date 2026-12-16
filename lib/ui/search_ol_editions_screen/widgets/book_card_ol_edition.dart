import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

class BookCardOLEdition extends StatelessWidget {
  const BookCardOLEdition({
    super.key,
    required this.edition,
    required this.onPressed,
  });

  final OLEditionResult edition;
  final Function() onPressed;

  static const height = 200.0;
  static const String coverBaseUrl = 'https://covers.openlibrary.org/';

  // shown only as a skeleton
  static final placeholder = OLEditionResult(
    title: 'Placeholder title',
    covers: [1],
    publishers: ['Publisher name'],
    publishDate: '2000',
  );

  // dates come in many formats, like "January 1, 2000" or "2000-01"
  String? _getYear() {
    final date = edition.publishDate;
    if (date == null) return null;

    return RegExp(r'\d{4}').firstMatch(date)?.group(0) ?? date;
  }

  @override
  Widget build(BuildContext context) {
    final publisher = edition.publishers?.firstOrNull;
    final year = _getYear();

    return InkWell(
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
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: CachedNetworkImage(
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
            if (publisher != null) _buildDetail(context, publisher),
            if (year != null) _buildDetail(context, year),
          ],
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
        child: Container(
          padding: const EdgeInsets.all(8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer.withAlpha(80),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Text(
            edition.title ?? '',
            textAlign: TextAlign.center,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
        ),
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
