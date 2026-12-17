import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/edition_languages.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/ol_search_result.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/common/no_cover_card.dart';
import 'package:skeletonizer/skeletonizer.dart';

class BookCardOL extends StatefulWidget {
  const BookCardOL({
    super.key,
    required this.result,
    required this.onEditionsPressed,
    required this.onAddBookPressed,
  });

  final OLSearchResultDoc result;
  final Function() onEditionsPressed;
  final Future<void> Function() onAddBookPressed;

  @override
  State<BookCardOL> createState() => _BookCardOLState();
}

class _BookCardOLState extends State<BookCardOL> {
  static const String coverBaseUrl = 'https://covers.openlibrary.org/';
  static const double _coverWidth = 120;
  static const double _coverHeight = 180;
  static const double _coversStackOffset = 6;

  bool _isAdding = false;

  OLSearchResultDoc get _work => widget.result;

  bool get _hasEditions => (_work.editionCount ?? 0) > 1;

  String get _title => _work.edition?.title ?? _work.title ?? '';

  String? get _subtitle =>
      _work.edition?.title != null ? _work.edition!.subtitle : _work.subtitle;

  // the work's title when the edition is a translation
  String? get _originalTitle {
    final title = _work.title;
    if (title == null || title.toLowerCase() == _title.toLowerCase()) {
      return null;
    }

    return title;
  }

  String get _author => _work.authorName?.join(', ') ?? '';

  int? get _cover => _work.edition?.cover ?? _work.coverI;

  String? get _series {
    final name = _work.seriesName?.firstOrNull;
    if (name == null) return null;

    final position = _work.seriesPosition?.firstOrNull;
    return position != null ? '$name #$position' : name;
  }

  String get _editionLine {
    final edition = _work.edition;

    return [
      editionLanguages[edition?.languageCode]?.fullName,
      edition?.publishers?.firstOrNull,
      edition?.year ?? _work.firstPublishYear?.toString(),
    ].nonNulls.join(' · ');
  }

  String? get _pages => _work.medianPages != null
      ? '${_work.medianPages} ${LocaleKeys.pages_lowercase.tr()}'
      : null;

  String? get _readCount => (_work.alreadyReadCount ?? 0) > 0
      ? LocaleKeys.readers_count.plural(_work.alreadyReadCount!)
      : null;

  Future<void> _onAddBookPressed() async {
    if (_isAdding) return;

    setState(() => _isAdding = true);
    await widget.onAddBookPressed();

    if (!mounted) return;
    setState(() => _isAdding = false);
  }

  @override
  Widget build(BuildContext context) {
    final isSkeleton = Skeletonizer.maybeOf(context)?.enabled ?? false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color:
              Theme.of(context).colorScheme.secondaryContainer.withAlpha(120),
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCover(context, isSkeleton),
                const SizedBox(width: 20),
                Expanded(child: _buildInfo(context)),
              ],
            ),
            const SizedBox(height: 10),
            Visibility(
              visible: !isSkeleton,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _buildActions(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context, bool isSkeleton) {
    final cover = _cover;

    // the cover keeps its own shape, the slot keeps the card from jumping
    return SizedBox(
      width: _coverWidth + _coversStackOffset * 2,
      height: _coverHeight + _coversStackOffset * 2,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: _coverWidth,
            maxHeight: _coverHeight,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_hasEditions && !isSkeleton) ...[
                _buildStackedEdition(context, 2),
                _buildStackedEdition(context, 1),
              ],
              cover != null
                  ? Skeleton.replace(
                      replacement: const Bone(
                        width: _coverWidth,
                        height: _coverHeight,
                        uniRadius: 2,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: CachedNetworkImage(
                          imageUrl: '${coverBaseUrl}b/id/$cover-M.jpg',
                          fit: BoxFit.contain,
                          fadeInDuration: context.motion(AppMotion.short),
                          fadeOutDuration: context.motion(AppMotion.short),
                          placeholder: (context, url) => const AppSkeletonizer(
                            zone: true,
                            child: Bone(
                              width: _coverWidth,
                              height: _coverHeight,
                              uniRadius: 2,
                            ),
                          ),
                          errorWidget: (context, url, error) =>
                              NoCoverCard(title: _title),
                        ),
                      ),
                    )
                  : NoCoverCard(title: _title),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStackedEdition(BuildContext context, int depth) {
    final offset = _coversStackOffset * depth;

    return Positioned(
      left: offset,
      top: -offset,
      right: -offset,
      bottom: offset,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .secondary
              .withAlpha(depth == 1 ? 90 : 50),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildInfo(BuildContext context) {
    final detailsStyle = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurface.withAlpha(179),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: _coversStackOffset * 2),
        if (_series != null)
          Text(
            _series!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: detailsStyle,
          ),
        Text(
          _title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (_subtitle != null)
          Text(
            _subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        if (_originalTitle != null)
          Text(
            _originalTitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: detailsStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        const SizedBox(height: 5),
        Text(
          _author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        const SizedBox(height: 5),
        for (final line in [_editionLine, _pages].nonNulls)
          if (line.isNotEmpty)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: detailsStyle,
            ),
      ],
    );
  }

  Widget _buildActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            _readCount ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface.withAlpha(179),
            ),
          ),
        ),
        if (_hasEditions) ...[
          FilledButton(
            onPressed: widget.onEditionsPressed,
            style: _buildButtonStyle().copyWith(
              backgroundColor: WidgetStatePropertyAll(
                Theme.of(context).colorScheme.secondary,
              ),
              foregroundColor: WidgetStatePropertyAll(
                Theme.of(context).colorScheme.onSecondary,
              ),
            ),
            child: Text(
              '${_work.editionCount} ${LocaleKeys.editions_lowercase.tr()}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
        ],
        FilledButton(
          onPressed: _onAddBookPressed,
          style: _buildButtonStyle(),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: _isAdding ? 0 : 1,
                child: Text(
                  LocaleKeys.add_book.tr(),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (_isAdding)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  ButtonStyle _buildButtonStyle() {
    return FilledButton.styleFrom(
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
    );
  }
}
