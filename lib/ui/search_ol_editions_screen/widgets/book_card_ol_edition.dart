import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

class BookCardOLEdition extends StatelessWidget {
  BookCardOLEdition({
    super.key,
    required this.title,
    required this.cover,
    required this.onPressed,
    required this.pages,
    this.publicationDate,
    this.publishers,
  });

  final String title;
  final int? cover;
  final int? pages;
  final Function() onPressed;
  final String? publicationDate;
  final List<String>? publishers;

  static const String coverBaseUrl = 'https://covers.openlibrary.org/';
  late final String coverUrl = '${coverBaseUrl}b/id/$cover-M.jpg';

  @override
  Widget build(BuildContext context) {
    final secondaryColor = Theme.of(context).colorScheme.onSurface.withAlpha(
          204,
        );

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
              child: cover != null
                  ? Skeleton.replace(
                      replacement: _buildCoverBone(),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: CachedNetworkImage(
                          imageUrl: coverUrl,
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
            (publishers != null && publishers!.isNotEmpty)
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      publishers![0],
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10, color: secondaryColor),
                    ),
                  )
                : const SizedBox.shrink(),
            publicationDate != null
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      publicationDate!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: secondaryColor),
                    ),
                  )
                : const SizedBox.shrink(),
          ],
        ),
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
            title,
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
