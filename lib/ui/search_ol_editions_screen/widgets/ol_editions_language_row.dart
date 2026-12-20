import 'package:flutter/material.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/ui/search_ol_editions_screen/widgets/widgets.dart';

class OLEditionsLanguageRow extends StatelessWidget {
  const OLEditionsLanguageRow({
    super.key,
    required this.language,
    required this.allLabel,
    required this.editions,
    required this.onAllPressed,
    required this.onEditionPressed,
    this.savedEditionIds = const {},
  });

  final String language;
  final String allLabel;
  final List<OLEditionResult> editions;
  final Function() onAllPressed;
  final Function(OLEditionResult) onEditionPressed;
  final Set<String> savedEditionIds;

  static const _maxEditions = 10;
  static const _cardWidth = 116.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          SizedBox(
            height: BookCardOLEdition.height,
            child: ListView.builder(
              key: PageStorageKey('editions_$language'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: editions.length.clamp(0, _maxEditions),
              itemExtent: _cardWidth,
              itemBuilder: (context, index) => BookCardOLEdition(
                edition: editions[index],
                isSaved: savedEditionIds.contains(
                  Book.parseOLEditionId(editions[index].key),
                ),
                onPressed: () => onEditionPressed(editions[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return InkWell(
      onTap: onAllPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                language,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              allLabel,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
