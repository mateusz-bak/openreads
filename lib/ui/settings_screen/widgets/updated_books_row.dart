import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/settings_screen/widgets/updated_book_cover.dart';

class UpdatedBooksRow extends StatefulWidget {
  const UpdatedBooksRow({
    super.key,
    required this.books,
    required this.onBookPressed,
    this.captionBuilder,
  });

  static const double height = 168;
  static const double _captionHeight = 24;

  final List<Book> books;
  final Future<void> Function(Book book, String heroTag) onBookPressed;
  final String? Function(Book book)? captionBuilder;

  double get _height => height + (captionBuilder != null ? _captionHeight : 0);

  @override
  State<UpdatedBooksRow> createState() => _UpdatedBooksRowState();
}

class _UpdatedBooksRowState extends State<UpdatedBooksRow> {
  static const double _coverWidth = 112;
  static const double _spacing = 10;

  final _listKey = GlobalKey<SliverAnimatedListState>();
  final _scrollController = ScrollController();
  final _shownBooks = <Book>[];
  final _waitingBooks = Queue<Book>();

  bool _isAddingCovers = false;
  bool _isBookOpen = false;

  // covers don't move under the finger or when browsing the older ones
  bool get _canAddCovers {
    if (_isBookOpen) return false;
    if (!_scrollController.hasClients) return true;

    return _scrollController.offset < _coverWidth / 2 &&
        !_scrollController.position.isScrollingNotifier.value;
  }

  void _updateCovers() {
    if (!mounted) return;

    final ids = widget.books.map((book) => book.id).toSet();
    final knownIds =
        [..._shownBooks, ..._waitingBooks].map((book) => book.id).toSet();

    _waitingBooks.removeWhere((book) => !ids.contains(book.id));
    _waitingBooks.addAll(
      widget.books.where((book) => !knownIds.contains(book.id)),
    );

    for (var i = _shownBooks.length - 1; i >= 0; i--) {
      if (ids.contains(_shownBooks[i].id)) continue;

      final book = _shownBooks.removeAt(i);
      _listKey.currentState?.removeItem(
        i,
        (context, animation) => _buildCover(book, animation),
        duration: context.motion(AppMotion.medium),
      );
    }

    _addWaitingCovers();
  }

  Future<void> _addWaitingCovers() async {
    if (_isAddingCovers) return;
    _isAddingCovers = true;

    final duration = context.motion(AppMotion.long);

    while (mounted && _waitingBooks.isNotEmpty && _canAddCovers) {
      _shownBooks.insert(0, _waitingBooks.removeFirst());
      _listKey.currentState?.insertItem(0, duration: duration);

      if (duration > Duration.zero) await Future.delayed(Durations.short2);
    }

    _isAddingCovers = false;
  }

  Future<void> _onBookPressed(Book book) async {
    _isBookOpen = true;
    await widget.onBookPressed(book, _getHeroTag(book));

    // the cover flies back to where it was before others push it
    await Future.delayed(AppMotion.long);
    if (!mounted) return;

    _isBookOpen = false;
    _addWaitingCovers();
  }

  String _getHeroTag(Book book) => 'ol_lookup_book_${book.id}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateCovers());
  }

  @override
  void didUpdateWidget(UpdatedBooksRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateCovers());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scrollBehavior = ScrollConfiguration.of(context);

    return SizedBox(
      height: widget._height,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          Future(_addWaitingCovers);
          return true;
        },
        child: CustomScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          // a mouse wheel scrolls only vertically
          scrollBehavior: scrollBehavior.copyWith(
            dragDevices: {
              ...scrollBehavior.dragDevices,
              PointerDeviceKind.mouse,
            },
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsetsDirectional.only(
                start: 20,
                end: 20 - _spacing,
              ),
              sliver: SliverAnimatedList(
                key: _listKey,
                itemBuilder: (context, index, animation) =>
                    _buildCover(_shownBooks[index], animation),
                findChildIndexCallback: (key) {
                  final index = _shownBooks.indexWhere(
                    (book) => ValueKey(book.id) == key,
                  );

                  return index == -1 ? null : index;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(Book book, Animation<double> animation) {
    return AnimatedBuilder(
      key: ValueKey(book.id),
      animation: animation,
      builder: (context, child) {
        final progress = Curves.easeOutBack.transform(animation.value);

        return Opacity(
          opacity: animation.value,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: math.max(0, progress),
            child: Transform.rotate(
              angle: (progress - 1) * math.pi / 22,
              child: child,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: _spacing),
        child: SizedBox(
          width: _coverWidth,
          height: widget._height,
          child: Column(
            children: [
              SizedBox(
                height: UpdatedBooksRow.height,
                child: UpdatedBookCover(
                  book: book,
                  heroTag: _getHeroTag(book),
                  onPressed: () => _onBookPressed(book),
                ),
              ),
              if (widget.captionBuilder != null) _buildCaption(book),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCaption(Book book) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        widget.captionBuilder!(book) ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
