import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';

class TagsField extends StatefulWidget {
  const TagsField({
    super.key,
    required this.hint,
    this.allBooks,
  });

  final String hint;
  final List<Book>? allBooks;

  @override
  State<TagsField> createState() => _TagsFieldState();
}

class _TagsFieldState extends State<TagsField> {
  final _controller = TextEditingController();

  // tags on open plus added ones, so a tapped chip does not move
  final Set<String> _tagsOfBook = {};

  void _addTag(String tag) {
    _tagsOfBook.add(tag);
    context.read<EditBookCubit>().addNewTag(tag);
    _controller.clear();
  }

  void _onSubmitted(String text) {
    final typed = text.trim();

    if (typed.isEmpty) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }

    final existing = _getAllTags().where(
      (tag) => tag.toLowerCase() == typed.toLowerCase(),
    );
    _addTag(existing.isNotEmpty ? existing.first : typed);
  }

  void _onChipTapped(String tag, bool selected) {
    if (selected) {
      context.read<EditBookCubit>().removeTag(tag);
    } else {
      context.read<EditBookCubit>().addNewTag(tag);
    }
  }

  List<String> _splitTags(String? tags) {
    return tags?.split('|||||').where((t) => t.isNotEmpty).toList() ?? [];
  }

  List<String> _getAllTags() {
    final uses = <String, int>{};

    for (final book in widget.allBooks ?? <Book>[]) {
      for (final tag in _splitTags(book.tags)) {
        uses[tag] = (uses[tag] ?? 0) + 1;
      }
    }

    for (final tag in _tagsOfBook) {
      uses.putIfAbsent(tag, () => 0);
    }

    int ofBook(String tag) => _tagsOfBook.contains(tag) ? 1 : 0;

    return uses.keys.toList()
      ..sort((a, b) {
        final byBook = ofBook(b) - ofBook(a);
        if (byBook != 0) return byBook;

        final byUse = uses[b]! - uses[a]!;
        if (byUse != 0) return byUse;

        return removeDiacritics(
          a.toLowerCase(),
        ).compareTo(removeDiacritics(b.toLowerCase()));
      });
  }

  @override
  void initState() {
    super.initState();

    _tagsOfBook.addAll(_splitTags(context.read<EditBookCubit>().state.tags));
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilterField(),
        BlocBuilder<EditBookCubit, Book>(
          builder: (context, state) => _buildChips(_splitTags(state.tags)),
        ),
      ],
    );
  }

  Widget _buildFilterField() {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withAlpha(128),
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: Row(
          children: [
            Icon(Icons.search, size: 18, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                maxLength: Constants.maxTagLength,
                // keeps the chips row visible above the keyboard
                scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 80),
                style: const TextStyle(fontSize: 14),
                onSubmitted: _onSubmitted,
                decoration: InputDecoration.collapsed(
                  hintText: widget.hint,
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ).copyWith(counterText: ''),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChips(List<String> selectedTags) {
    final typed = _controller.text.trim();
    final query = normalizeForSearch(typed);
    final allTags = _getAllTags();

    final isNew = typed.isNotEmpty &&
        !allTags.any((tag) => tag.toLowerCase() == typed.toLowerCase());
    final shownTags = query.isEmpty
        ? allTags
        : allTags
            .where((tag) => normalizeForSearch(tag).contains(query))
            .toList();

    if (!isNew && shownTags.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 8,
          children: [
            if (isNew) _buildNewTagChip(typed),
            for (final tag in shownTags)
              _buildTagChip(tag, selectedTags.contains(tag)),
          ],
        ),
      ),
    );
  }

  Widget _buildNewTagChip(String tag) {
    final colorScheme = Theme.of(context).colorScheme;

    return ActionChip(
      label: Text('+ $tag'),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: colorScheme.primary,
      ),
      side: BorderSide(color: colorScheme.outline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onPressed: () => _addTag(tag),
    );
  }

  Widget _buildTagChip(String tag, bool selected) {
    final colorScheme = Theme.of(context).colorScheme;

    return FilterChip(
      label: Text(tag),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color:
            selected ? colorScheme.onSecondaryContainer : colorScheme.onSurface,
      ),
      selected: selected,
      selectedColor: colorScheme.secondaryContainer,
      checkmarkColor: colorScheme.onSecondaryContainer,
      side: BorderSide(
        color: selected ? colorScheme.secondaryContainer : colorScheme.outline,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (_) => _onChipTapped(tag, selected),
    );
  }
}
