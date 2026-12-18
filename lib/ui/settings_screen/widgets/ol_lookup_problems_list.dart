import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_lookup_result.dart';
import 'package:openreads/ui/settings_screen/widgets/ol_lookup_problem_tile.dart';

class OLLookupProblemsList extends StatefulWidget {
  const OLLookupProblemsList({
    super.key,
    required this.results,
    required this.onBookPressed,
    required this.onEditPressed,
    required this.onTryAgainPressed,
  });

  final List<OLLookupResult> results;
  final Function(Book book) onBookPressed;
  final Function(Book book) onEditPressed;
  final Function(OLLookupResult result) onTryAgainPressed;

  @override
  State<OLLookupProblemsList> createState() => _OLLookupProblemsListState();
}

class _OLLookupProblemsListState extends State<OLLookupProblemsList> {
  static const _rowsAddedOneByOne = 10;

  final _listKey = GlobalKey<SliverAnimatedListState>();
  final _shownResults = <OLLookupResult>[];

  bool _isAddingRows = false;

  void _updateRows() {
    if (!mounted) return;

    final ids = widget.results.map((result) => result.book.id).toSet();

    for (var i = _shownResults.length - 1; i >= 0; i--) {
      if (ids.contains(_shownResults[i].book.id)) continue;

      final result = _shownResults.removeAt(i);
      _listKey.currentState?.removeItem(
        i,
        (context, animation) => _buildTile(result, animation),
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
      final shownIds = _shownResults.map((result) => result.book.id).toSet();
      final newResults = widget.results
          .where((result) => !shownIds.contains(result.book.id))
          .toList();
      if (newResults.isEmpty) break;

      final isOneByOne =
          _shownResults.length < _rowsAddedOneByOne && duration > Duration.zero;

      for (final result in isOneByOne ? newResults.take(1) : newResults) {
        _shownResults.add(result);
        _listKey.currentState?.insertItem(
          _shownResults.length - 1,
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
  void didUpdateWidget(OLLookupProblemsList oldWidget) {
    super.didUpdateWidget(oldWidget);

    final resultsById = {
      for (final result in widget.results) result.book.id: result,
    };
    for (var i = 0; i < _shownResults.length; i++) {
      _shownResults[i] =
          resultsById[_shownResults[i].book.id] ?? _shownResults[i];
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _updateRows());
  }

  @override
  Widget build(BuildContext context) {
    return SliverAnimatedList(
      key: _listKey,
      itemBuilder: (context, index, animation) =>
          _buildTile(_shownResults[index], animation),
    );
  }

  Widget _buildTile(OLLookupResult result, Animation<double> animation) {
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
          child: OLLookupProblemTile(
            result: result,
            onPressed: () => widget.onBookPressed(result.book),
            onEditPressed: () => widget.onEditPressed(result.book),
            onTryAgainPressed: () => widget.onTryAgainPressed(result),
          ),
        ),
      ),
    );
  }
}
