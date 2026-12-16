import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/missing_cover.dart';
import 'package:openreads/ui/settings_screen/widgets/missing_cover_tile.dart';

class MissingCoversList extends StatefulWidget {
  const MissingCoversList({
    super.key,
    required this.missingCovers,
    required this.onBookPressed,
    required this.onEditPressed,
    required this.onTryAgainPressed,
  });

  final List<MissingCover> missingCovers;
  final Function(Book book) onBookPressed;
  final Function(Book book) onEditPressed;
  final Function(MissingCover missingCover) onTryAgainPressed;

  @override
  State<MissingCoversList> createState() => _MissingCoversListState();
}

class _MissingCoversListState extends State<MissingCoversList> {
  static const _rowsAddedOneByOne = 10;

  final _listKey = GlobalKey<SliverAnimatedListState>();
  final _shownCovers = <MissingCover>[];

  bool _isAddingRows = false;

  void _updateRows() {
    if (!mounted) return;

    final ids = widget.missingCovers.map((cover) => cover.book.id).toSet();

    for (var i = _shownCovers.length - 1; i >= 0; i--) {
      if (ids.contains(_shownCovers[i].book.id)) continue;

      final cover = _shownCovers.removeAt(i);
      _listKey.currentState?.removeItem(
        i,
        (context, animation) => _buildTile(cover, animation),
        duration: context.motion(AppMotion.medium),
      );
    }

    _addRows();
  }

  Future<void> _addRows() async {
    if (_isAddingRows) return;
    _isAddingRows = true;

    final duration = context.motion(AppMotion.medium);

    while (mounted) {
      final shownIds = _shownCovers.map((cover) => cover.book.id).toSet();
      final newCovers = widget.missingCovers
          .where((cover) => !shownIds.contains(cover.book.id))
          .toList();
      if (newCovers.isEmpty) break;

      final isOneByOne =
          _shownCovers.length < _rowsAddedOneByOne && duration > Duration.zero;

      for (final cover in isOneByOne ? newCovers.take(1) : newCovers) {
        _shownCovers.add(cover);
        _listKey.currentState?.insertItem(
          _shownCovers.length - 1,
          // animated rows have no height at first, so a long list
          // would build all of them at once
          duration: isOneByOne ? duration : Duration.zero,
        );
      }

      if (isOneByOne) await Future.delayed(Durations.short2);
    }

    _isAddingRows = false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateRows());
  }

  @override
  void didUpdateWidget(MissingCoversList oldWidget) {
    super.didUpdateWidget(oldWidget);

    final covers = {
      for (final cover in widget.missingCovers) cover.book.id: cover,
    };
    for (var i = 0; i < _shownCovers.length; i++) {
      _shownCovers[i] = covers[_shownCovers[i].book.id] ?? _shownCovers[i];
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _updateRows());
  }

  @override
  Widget build(BuildContext context) {
    return SliverAnimatedList(
      key: _listKey,
      itemBuilder: (context, index, animation) =>
          _buildTile(_shownCovers[index], animation),
    );
  }

  Widget _buildTile(MissingCover missingCover, Animation<double> animation) {
    final position = animation.drive(CurveTween(curve: AppMotion.enter));

    return SizeTransition(
      sizeFactor: position,
      child: FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: position.drive(
            Tween(begin: const Offset(0.2, 0), end: Offset.zero),
          ),
          textDirection: Directionality.of(context),
          child: MissingCoverTile(
            missingCover: missingCover,
            onPressed: () => widget.onBookPressed(missingCover.book),
            onEditPressed: () => widget.onEditPressed(missingCover.book),
            onTryAgainPressed: () => widget.onTryAgainPressed(missingCover),
          ),
        ),
      ),
    );
  }
}
