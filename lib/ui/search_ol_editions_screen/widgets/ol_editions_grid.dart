import 'package:flutter/material.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:openreads/ui/search_ol_editions_screen/widgets/widgets.dart';

class OLEditionsGrid extends StatelessWidget {
  const OLEditionsGrid({
    super.key,
    required this.editions,
    required this.skeletonsCount,
    required this.onEditionPressed,
    this.savedEditionIds = const {},
  });

  final List<OLEditionResult> editions;
  final int skeletonsCount;
  final Function(OLEditionResult) onEditionPressed;
  final Set<String> savedEditionIds;

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      child: GridView.builder(
        padding: EdgeInsets.fromLTRB(
          10,
          0,
          10,
          10 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: editions.length + skeletonsCount,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 5,
          mainAxisSpacing: 10,
          mainAxisExtent: BookCardOLEdition.height,
        ),
        itemBuilder: (context, index) => index < editions.length
            ? BookCardOLEdition(
                edition: editions[index],
                isSaved: savedEditionIds.contains(
                  Book.parseOLEditionId(editions[index].key),
                ),
                onPressed: () => onEditionPressed(editions[index]),
              )
            : AppSkeletonizer(
                child: BookCardOLEdition(
                  edition: BookCardOLEdition.placeholder,
                  onPressed: () {},
                ),
              ),
      ),
    );
  }
}
