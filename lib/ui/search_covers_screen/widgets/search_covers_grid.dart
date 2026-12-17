import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/generated/locale_keys.g.dart';

import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

class SearchCoversGrid extends StatefulWidget {
  const SearchCoversGrid({
    super.key,
    required this.pagingController,
  });

  final PagingController<int, String> pagingController;

  @override
  State<SearchCoversGrid> createState() => _SearchCoversGridState();
}

class _SearchCoversGridState extends State<SearchCoversGrid> {
  // tiles rebuilt after scrolling keep their size instead of jumping
  final Map<String, double> _aspectRatios = {};

  // no skeleton for these after scrolling back, they take no space
  final Set<String> _failedCovers = {};

  void _rememberAspectRatio(String imageURL, ImageProvider imageProvider) {
    if (_aspectRatios.containsKey(imageURL)) return;

    final stream = imageProvider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      _aspectRatios[imageURL] = info.image.width / info.image.height;
      stream.removeListener(listener);
    });
    stream.addListener(listener);
  }

  void _editSelectedCover({
    required BuildContext context,
    required Uint8List? bytes,
  }) async {
    if (bytes == null) return;
    final croppedPhoto = await cropImage(context, bytes);

    if (croppedPhoto == null) return;
    final croppedPhotoBytes = await croppedPhoto.readAsBytes();

    await generateBlurHash(croppedPhotoBytes, context);

    context.read<EditBookCoverCubit>().setCover(croppedPhotoBytes);
    context.read<EditBookCubit>().setHasCover(true);

    Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Scrollbar(
        child: PagingListener(
          controller: widget.pagingController,
          builder: (context, state, fetchNextPage) => PagedMasonryGridView(
            state: state,
            fetchNextPage: fetchNextPage,
            padding: const EdgeInsets.all(10),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            gridDelegateBuilder: (context) =>
                const SliverSimpleGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            builderDelegate: _createBuilderDelegate(context),
          ),
        ),
      ),
    );
  }

  PagedChildBuilderDelegate<String> _createBuilderDelegate(
    BuildContext context,
  ) {
    return PagedChildBuilderDelegate<String>(
      firstPageProgressIndicatorBuilder: (_) => _buildGridSkeleton(),
      newPageProgressIndicatorBuilder: (_) => _buildCoverSkeleton(),
      firstPageErrorIndicatorBuilder: (_) => _buildError(
        onRetry: widget.pagingController.refresh,
      ),
      newPageErrorIndicatorBuilder: (_) => _buildError(
        onRetry: widget.pagingController.fetchNextPage,
      ),
      itemBuilder: (context, imageURL, _) => _aspectRatios.containsKey(imageURL)
          ? AspectRatio(
              aspectRatio: _aspectRatios[imageURL]!,
              child: _buildCover(imageURL),
            )
          : _buildCover(imageURL),
    );
  }

  Widget _buildCover(String imageURL) {
    final mediaQuery = MediaQuery.of(context);

    // full size covers fill the image cache and get reloaded after scrolling
    final tileWidth =
        (mediaQuery.size.width / 2 * mediaQuery.devicePixelRatio).round();

    return CachedNetworkImage(
      imageUrl: imageURL,
      memCacheWidth: tileWidth,
      fadeInDuration: context.motion(AppMotion.short),
      // a fading skeleton would hold its size and then the tile would jump
      fadeOutDuration: Duration.zero,
      imageBuilder: (context, imageProvider) {
        // imageBuilder gets the full size provider, resize it the same way
        final resizedImage = ResizeImage(imageProvider, width: tileWidth);

        _rememberAspectRatio(imageURL, resizedImage);

        return InkWell(
          onTap: () async {
            final file = await DefaultCacheManager().getSingleFile(imageURL);
            final bytes = await file.readAsBytes();

            if (!context.mounted) return;
            _editSelectedCover(context: context, bytes: bytes);
          },
          borderRadius: BorderRadius.circular(cornerRadius),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(cornerRadius),
            child: Image(image: resizedImage, fit: BoxFit.cover),
          ),
        );
      },
      placeholder: (context, url) => _failedCovers.contains(url)
          ? const SizedBox()
          : _buildCoverSkeleton(),
      errorWidget: (context, url, error) {
        _failedCovers.add(url);

        return const SizedBox();
      },
    );
  }

  Widget _buildGridSkeleton() {
    return Align(
      alignment: Alignment.topCenter,
      child: Column(
        children: List.generate(
          3,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(child: _buildCoverSkeleton()),
                const SizedBox(width: 10),
                Expanded(child: _buildCoverSkeleton()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // most covers are 2:3
  Widget _buildCoverSkeleton() {
    return AspectRatio(
      aspectRatio: 2 / 3,
      child: AppSkeletonizer(
        zone: true,
        child: Bone(
          width: double.infinity,
          height: double.infinity,
          uniRadius: cornerRadius,
        ),
      ),
    );
  }

  Widget _buildError({required Function() onRetry}) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            LocaleKeys.cover_search_error.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 15),
          FilledButton.tonal(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(cornerRadius),
              ),
            ),
            child: Text(LocaleKeys.try_again.tr()),
          ),
        ],
      ),
    );
  }
}
