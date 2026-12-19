import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/book_favourite_chip.dart';

class BookFormSummary extends StatelessWidget {
  const BookFormSummary({
    super.key,
    required this.cover,
  });

  final Widget cover;

  String _buildMeta(Book book) {
    return [
      if (book.publisher != null && book.publisher!.isNotEmpty) book.publisher,
      if (book.publicationYear != null) book.publicationYear,
      if (book.originalPublicationYear != null)
        '${LocaleKeys.first_published.tr()} ${book.originalPublicationYear}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) =>
          p.title != c.title ||
          p.subtitle != c.subtitle ||
          p.author != c.author ||
          p.publisher != c.publisher ||
          p.publicationYear != c.publicationYear ||
          p.originalPublicationYear != c.originalPublicationYear,
      builder: (context, book) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              cover,
              const SizedBox(width: 16),
              Expanded(child: _buildTexts(context, book)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTexts(BuildContext context, Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    final meta = _buildMeta(book);
    final subtitle = book.subtitle ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            book.title.isNotEmpty ? book.title : LocaleKeys.title.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.25,
              color:
                  book.title.isNotEmpty ? null : colorScheme.onSurfaceVariant,
            ),
          ),
          if (subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.3,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            book.author.isNotEmpty ? book.author : LocaleKeys.author.tr(),
            style: TextStyle(
              fontSize: 14,
              color:
                  book.author.isNotEmpty ? null : colorScheme.onSurfaceVariant,
            ),
          ),
          if (meta.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                meta,
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 8),
          const BookFavouriteChip(),
        ],
      ),
    );
  }
}
