import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/missing_cover.dart';

class MissingCoverTile extends StatelessWidget {
  const MissingCoverTile({
    super.key,
    required this.missingCover,
    required this.onPressed,
    required this.onEditPressed,
    required this.onTryAgainPressed,
  });

  final MissingCover missingCover;
  final Function() onPressed;
  final Function() onEditPressed;
  final Function() onTryAgainPressed;

  String _getReasonText() {
    switch (missingCover.reason) {
      case MissingCoverReason.noIsbn:
        return LocaleKeys.no_isbn.tr();
      case MissingCoverReason.notFound:
        return LocaleKeys.cover_not_found_in_ol.tr();
      case MissingCoverReason.downloadFailed:
        return LocaleKeys.download_failed.tr();
      case MissingCoverReason.removed:
        return LocaleKeys.no_cover.tr();
    }
  }

  String _getButtonText() {
    switch (missingCover.reason) {
      case MissingCoverReason.noIsbn:
        return LocaleKeys.edit_book.tr();
      case MissingCoverReason.notFound:
      case MissingCoverReason.removed:
        return LocaleKeys.edit_cover.tr();
      case MissingCoverReason.downloadFailed:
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
            Container(
              width: 40,
              height: 60,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primaryContainer
                    .withAlpha(80),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    missingCover.book.title,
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

  Widget _buildButton() {
    if (missingCover.isLoading) {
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
      onPressed: missingCover.reason == MissingCoverReason.downloadFailed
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
