import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/resources/open_library_service.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/search_ol_editions_screen/widgets/widgets.dart';

class OLEditionsGrid extends StatefulWidget {
  const OLEditionsGrid({
    super.key,
    required this.work,
    required this.editionsCount,
    required this.saveEdition,
    required this.onlyEditionsWithCovers,
  });

  final String work;
  final int editionsCount;
  final bool onlyEditionsWithCovers;

  final Function({
    required OLEditionResult result,
    required int? cover,
    String? work,
  }) saveEdition;

  @override
  State<OLEditionsGrid> createState() => _OLEditionsGridState();
}

class _OLEditionsGridState extends State<OLEditionsGrid> {
  static const _pageSize = 50;
  static const _gridPadding = 10.0;
  static const _gridSpacing = 10.0;
  static const _cardHeight = 225.0;

  late final _pagingController = PagingController<int, OLEditionResult>(
    fetchPage: (pageKey) => _fetchPage(pageKey),
    getNextPageKey: (state) =>
        _isLastPageLoaded(state) ? null : state.nextIntPageKey,
  );

  bool _isLastPageLoaded(PagingState<int, OLEditionResult> state) {
    final pages = state.pages;

    return pages != null && pages.last.length < _pageSize;
  }

  Future<List<OLEditionResult>> _fetchPage(int pageKey) async {
    try {
      return await OpenLibraryService().getEditions(
        work: widget.work,
        offset: (pageKey - 1) * _pageSize,
        limit: _pageSize,
      );
    } catch (error) {
      // TODO: Handle error and show message to user
      return [];
    }
  }

  PagingState<int, OLEditionResult> _getVisibleState(
    PagingState<int, OLEditionResult> state,
  ) {
    // otherwise a loading card shows for a moment after the last edition
    if (_isLastPageLoaded(state)) state = state.copyWith(hasNextPage: false);

    if (!widget.onlyEditionsWithCovers) return state;

    final filtered = state.filterItems(
      (edition) => edition.covers != null && edition.covers!.isNotEmpty,
    );

    // no covers so far, without pages the grid keeps loading the next ones
    if (state.hasNextPage && (filtered.items?.isEmpty ?? false)) {
      return filtered.copyWith(pages: null, keys: null);
    }

    return filtered;
  }

  @override
  void dispose() {
    _pagingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Scrollbar(
        child: PagingListener(
          controller: _pagingController,
          builder: (context, state, fetchNextPage) =>
              PagedGridView<int, OLEditionResult>(
            state: _getVisibleState(state),
            fetchNextPage: fetchNextPage,
            padding: const EdgeInsets.all(_gridPadding),
            showNewPageErrorIndicatorAsGridChild: false,
            showNoMoreItemsIndicatorAsGridChild: false,
            builderDelegate: PagedChildBuilderDelegate<OLEditionResult>(
              invisibleItemsThreshold: 12,
              firstPageProgressIndicatorBuilder: (_) =>
                  _buildFirstPageSkeleton(),
              newPageProgressIndicatorBuilder: (_) => _buildCardSkeleton(),
              itemBuilder: (context, item, index) => BookCardOLEdition(
                publishers: item.publishers,
                publicationDate: item.publishDate,
                title: item.title ?? '',
                pages: item.numberOfPages,
                cover: item.covers != null && item.covers!.isNotEmpty
                    ? item.covers![0]
                    : null,
                onPressed: () => widget.saveEdition(
                  result: item,
                  cover: item.covers != null && item.covers!.isNotEmpty
                      ? item.covers![0]
                      : null,
                  work: item.works != null && item.works!.isNotEmpty
                      ? item.works![0].key
                      : null,
                ),
              ),
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              childAspectRatio: 5 / 8.0,
              crossAxisCount: 2,
              crossAxisSpacing: _gridSpacing,
              mainAxisSpacing: _gridSpacing,
              mainAxisExtent: _cardHeight,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFirstPageSkeleton() {
    final cardsCount = widget.editionsCount.clamp(1, 6);

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(_gridPadding),
        child: Column(
          children: [
            for (var i = 0; i < cardsCount; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: _gridSpacing),
                child: Row(
                  children: [
                    Expanded(child: _buildCardSkeleton()),
                    const SizedBox(width: _gridSpacing),
                    Expanded(
                      child: i + 1 < cardsCount
                          ? _buildCardSkeleton()
                          : const SizedBox(),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // a real card with placeholder data, never shown as text
  Widget _buildCardSkeleton() {
    return SizedBox(
      height: _cardHeight,
      child: AppSkeletonizer(
        child: BookCardOLEdition(
          title: 'Placeholder title',
          cover: 0,
          pages: null,
          publishers: const ['Publisher name'],
          publicationDate: 'January 1, 2000',
          onPressed: () {},
        ),
      ),
    );
  }
}
