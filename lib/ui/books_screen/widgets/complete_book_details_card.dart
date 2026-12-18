import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/complete_book_details_card_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/settings_screen/complete_book_details_screen.dart';

class CompleteBookDetailsCard extends StatelessWidget {
  const CompleteBookDetailsCard({super.key});

  Future<void> _startLookup(BuildContext context) async {
    final cardCubit = context.read<CompleteBookDetailsCardCubit>();
    final hideDelay = context.motion(AppMotion.medium);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CompleteBookDetailsScreen(),
      ),
    );

    // hidden after the screen covers the list
    await Future.delayed(hideDelay);
    cardCubit.hide();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompleteBookDetailsCardCubit, bool>(
      builder: (context, isCardShown) {
        return StreamBuilder<List<Book>>(
          stream: bookCubit.allBooks,
          builder: (context, snapshot) {
            final count = snapshot.data
                    ?.where(CompleteBookDetailsScreen.canBeCompleted)
                    .length ??
                0;
            final isShown = isCardShown && count > 0;

            return ClipRect(
              child: AnimatedAlign(
                alignment: Alignment.topCenter,
                heightFactor: isShown ? 1 : 0,
                duration: context.motion(AppMotion.medium),
                curve: AppMotion.standard,
                child: AnimatedOpacity(
                  opacity: isShown ? 1 : 0,
                  duration: context.motion(AppMotion.short),
                  curve: AppMotion.standard,
                  child: _buildCard(context, count),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCard(BuildContext context, int count) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card.outlined(
      margin: const EdgeInsets.fromLTRB(9, 0, 9, 8),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(15, 3, 3, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _buildText(context, count),
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      context.read<CompleteBookDetailsCardCubit>().hide(),
                  icon: Icon(
                    Icons.close,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: TextButton(
                onPressed: () => _startLookup(context),
                child: Text(LocaleKeys.start_button.tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildText(BuildContext context, int count) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${LocaleKeys.complete_book_details.tr()} ($count)',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          LocaleKeys.complete_book_details_explanation.tr(),
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
