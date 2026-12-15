import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/cubit/display_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/books_screen/widgets/widgets.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';

class DisplayPreview extends StatelessWidget {
  const DisplayPreview({super.key});

  static const double height = 220;
  static const int numberOfBooks = 6;

  // used when the library is empty, so the preview still shows cards
  List<Book> _buildPlaceholderBooks() {
    return List.generate(
      numberOfBooks,
      (index) => Book(
        title: 'Placeholder book title',
        author: 'Author name',
        status: BookStatus.read,
        tags: 'tag|||||tag',
        readings: List.empty(),
        dateAdded: DateTime(2000),
        dateModified: DateTime(2000),
      ),
    );
  }

  // books with covers first, and placeholder tags, so every display
  // option has something to show
  List<Book> _pickBooks(List<Book> allBooks) {
    final candidates = allBooks.take(50).toList();
    final withCover = candidates.where((book) => book.getCoverFile() != null);
    final withoutCover = candidates.where(
      (book) => book.getCoverFile() == null,
    );

    return [...withCover, ...withoutCover]
        .take(numberOfBooks)
        .map((book) => book.copyWith(tags: book.tags ?? 'tag|||||tag'))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(cornerRadius),
          child: IgnorePointer(
            child: StreamBuilder<List<Book>>(
              stream: bookCubit.allBooks,
              builder: (context, snapshot) {
                final books = (snapshot.data ?? []).isNotEmpty
                    ? _pickBooks(snapshot.data!)
                    : _buildPlaceholderBooks();

                return BlocBuilder<DisplayCubit, DisplayState>(
                  builder: (context, state) {
                    return AnimatedSwitcher(
                      duration: context.motion(AppMotion.medium),
                      child: AppSkeletonizer(
                        key: ValueKey(state.type),
                        shimmer: false,
                        containersColor:
                            Theme.of(context).colorScheme.surfaceContainerLow,
                        child: KeyedSubtree(
                          key: ValueKey(state),
                          child: _buildBooks(state, books),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBooks(DisplayState state, List<Book> books) {
    final isGrid = state.type == DisplayType.grid ||
        state.type == DisplayType.detailedGrid;

    return CustomScrollView(
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        NumberOfBooks(
          filteredBooksCount: books.length,
          allBooksCount: books.length,
        ),
        isGrid ? _buildGrid(state, books) : _buildList(state, books),
      ],
    );
  }

  Widget _buildList(DisplayState state, List<Book> books) {
    return SliverList.builder(
      itemCount: books.length,
      itemBuilder: (context, index) {
        final heroTag = 'display_preview_${state.type.name}_$index';

        if (state.type == DisplayType.compactList) {
          return BookCardListCompact(
            book: books[index],
            heroTag: heroTag,
            addBottomPadding: false,
            onPressed: () {},
          );
        }

        return BookCardList(
          book: books[index],
          heroTag: heroTag,
          addBottomPadding: false,
          onPressed: () {},
        );
      },
    );
  }

  Widget _buildGrid(DisplayState state, List<Book> books) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      sliver: SliverGrid.builder(
        // same as BooksGrid
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: state.gridSize,
          childAspectRatio: state.type == DisplayType.detailedGrid &&
                  !state.showTitleOverCover
              ? 1 / 1.7
              : 1 / 1.5,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: books.length,
        itemBuilder: (context, index) {
          final heroTag = 'display_preview_${state.type.name}_$index';

          if (state.type == DisplayType.detailedGrid) {
            return BookCardGridDetailed(
              book: books[index],
              heroTag: heroTag,
              addBottomPadding: false,
              onPressed: () {},
            );
          }

          return BookCardGrid(
            book: books[index],
            heroTag: heroTag,
            addBottomPadding: false,
            onPressed: () {},
          );
        },
      ),
    );
  }
}
