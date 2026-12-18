import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/ol_lookup_result.dart';

class OLLookupProblemTile extends StatelessWidget {
  const OLLookupProblemTile({
    super.key,
    required this.result,
    required this.onPressed,
    required this.onEditPressed,
    required this.onTryAgainPressed,
  });

  final OLLookupResult result;
  final Function() onPressed;
  final Function() onEditPressed;
  final Function() onTryAgainPressed;

  String _getReasonText() {
    switch (result.reason) {
      case OLLookupProblem.noIsbn:
        return LocaleKeys.no_isbn.tr();
      case OLLookupProblem.notFound:
        return LocaleKeys.cover_not_found_in_ol.tr();
      case OLLookupProblem.downloadFailed:
        return LocaleKeys.download_failed.tr();
      case OLLookupProblem.removed:
        return LocaleKeys.no_cover.tr();
      case OLLookupProblem.bookNotFound:
        return LocaleKeys.no_search_results.tr();
    }
  }

  String _getButtonText() {
    switch (result.reason) {
      case OLLookupProblem.noIsbn:
      case OLLookupProblem.bookNotFound:
        return LocaleKeys.edit_book.tr();
      case OLLookupProblem.notFound:
      case OLLookupProblem.removed:
        return LocaleKeys.edit_cover.tr();
      case OLLookupProblem.downloadFailed:
        return LocaleKeys.try_again.tr();
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            _buildCover(context),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _getReasonText(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _buildButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context) {
    final coverFile = result.book.getCoverFile();

    if (coverFile != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Image.file(
          coverFile,
          width: 40,
          height: 60,
          fit: BoxFit.cover,
        ),
      );
    }

    return Container(
      width: 40,
      height: 60,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withAlpha(80),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildButton() {
    if (result.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return FilledButton.tonal(
      onPressed: result.reason == OLLookupProblem.downloadFailed
          ? onTryAgainPressed
          : onEditPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
      ),
      child: Text(_getButtonText()),
    );
  }
}
