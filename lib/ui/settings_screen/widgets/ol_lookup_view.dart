import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_lookup_result.dart';
import 'package:openreads/ui/add_book_screen/add_book_screen.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/settings_screen/widgets/ol_lookup_problems_list.dart';
import 'package:openreads/ui/settings_screen/widgets/updated_books_row.dart';

// layout of the screens that look up books in Open Library
class OLLookupView extends StatelessWidget {
  const OLLookupView({
    super.key,
    required this.title,
    required this.explanation,
    required this.updatedTitle,
    required this.problemsTitle,
    required this.isStarted,
    required this.isRunning,
    required this.progress,
    required this.checkedBooks,
    required this.totalBooks,
    required this.updatedBooks,
    required this.problems,
    required this.canTryAgain,
    required this.onStartPressed,
    required this.onTryAgainAllPressed,
    required this.onTryAgainPressed,
    this.captionBuilder,
  });

  final String title;
  final String explanation;
  final String updatedTitle;
  final String problemsTitle;
  final bool isStarted;
  final bool isRunning;
  final double progress;
  final int checkedBooks;
  final int totalBooks;
  final List<Book> updatedBooks;
  final List<OLLookupResult> problems;
  final bool canTryAgain;
  final Function() onStartPressed;
  final Function() onTryAgainAllPressed;
  final Function(OLLookupResult result) onTryAgainPressed;
  final String? Function(Book book)? captionBuilder;

  Future<void> _openBook(
    BuildContext context,
    Book book,
    String heroTag,
  ) async {
    final currentBook = await bookCubit.getBook(book.id!);
    if (currentBook == null || !context.mounted) return;

    context.read<CurrentBookCubit>().setBook(currentBook);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookScreen(heroTag: heroTag),
      ),
    );
  }

  Future<void> _editBook(BuildContext context, Book book) async {
    final currentBook = await bookCubit.getBook(book.id!);
    if (currentBook == null || !context.mounted) return;

    context.read<EditBookCubit>().setBook(currentBook);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AddBookScreen(editingExistingBook: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          isRunning ? _buildProgressBar(context) : const SizedBox(height: 4),
          Expanded(
            child: Scrollbar(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: isStarted
                        ? _buildUpdatedBooks(context)
                        : _buildExplanation(context),
                  ),
                  if (problems.isNotEmpty)
                    SliverToBoxAdapter(child: _buildProblemsHeader()),
                  OLLookupProblemsList(
                    key: const ValueKey('ol_lookup_problems'),
                    results: problems,
                    onBookPressed: (book) => _openBook(
                      context,
                      book,
                      'ol_lookup_book_${book.id}',
                    ),
                    onEditPressed: (book) => _editBook(context, book),
                    onTryAgainPressed: onTryAgainPressed,
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress),
      duration: context.motion(AppMotion.medium),
      curve: AppMotion.standard,
      builder: (context, value, _) => LinearProgressIndicator(
        minHeight: 4,
        // nothing is checked until the first lookup ends
        value: value == 0 ? null : value,
      ),
    );
  }

  Widget _buildExplanation(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            explanation,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          _buildStartButton(context),
        ],
      ),
    );
  }

  ElevatedButton _buildStartButton(BuildContext context) {
    return ElevatedButton(
      onPressed: onStartPressed,
      style: ElevatedButton.styleFrom(
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.secondary,
        foregroundColor: Theme.of(context).colorScheme.onSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
      ),
      child: Text(LocaleKeys.start_button.tr()),
    );
  }

  Widget _buildUpdatedBooks(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$updatedTitle (${updatedBooks.length})',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(width: 20),
              Text(
                '$checkedBooks/$totalBooks',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
        if (isRunning || updatedBooks.isNotEmpty)
          UpdatedBooksRow(
            books: updatedBooks,
            onBookPressed: (book, heroTag) => _openBook(context, book, heroTag),
            captionBuilder: captionBuilder,
          ),
      ],
    );
  }

  Widget _buildProblemsHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$problemsTitle (${problems.length})',
                style: const TextStyle(fontSize: 16),
              ),
            ),
            if (canTryAgain)
              TextButton(
                onPressed: onTryAgainAllPressed,
                child: Text(LocaleKeys.try_again.tr()),
              ),
          ],
        ),
      ),
    );
  }
}
