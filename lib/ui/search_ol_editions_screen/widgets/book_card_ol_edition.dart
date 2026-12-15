import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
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
    return Padding(
      padding: cover != null ? EdgeInsets.zero : const EdgeInsets.all(5),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: cover == null
                ? Theme.of(context).colorScheme.primaryContainer.withAlpha(80)
                : null,
            borderRadius: BorderRadius.circular(cornerRadius),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cover != null
                  ? Expanded(
                      child: Skeleton.replace(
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
                      ),
                    )
                  : Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 20,
                                textAlign: TextAlign.start,
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                pages != null
                                    ? Text(
                                        '$pages ${LocaleKeys.pages_lowercase.tr()}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onBackground
                                              .withOpacity(0.6),
                                        ),
                                      )
                                    : const SizedBox(),
                                publicationDate != null
                                    ? Text(publicationDate!)
                                    : const SizedBox.shrink(),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
              (publishers != null && publishers!.isNotEmpty)
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              publishers![0],
                              textAlign: cover != null
                                  ? TextAlign.center
                                  : TextAlign.start,
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onBackground
                                    .withOpacity(0.8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
              publicationDate != null && cover != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              publicationDate!,
                              textAlign: cover != null
                                  ? TextAlign.center
                                  : TextAlign.start,
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onBackground
                                    .withOpacity(0.8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ],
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
