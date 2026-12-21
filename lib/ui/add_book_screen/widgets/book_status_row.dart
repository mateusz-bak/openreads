import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/add_book_screen/widgets/book_status_icon.dart';

class BookStatusRow extends StatelessWidget {
  const BookStatusRow({
    super.key,
    required this.animDuration,
  });

  final Duration animDuration;

  static const _statuses = [
    BookStatus.read,
    BookStatus.inProgress,
    BookStatus.forLater,
    BookStatus.unfinished,
  ];

  static const _icons = [
    Icons.done,
    Icons.autorenew,
    Icons.timelapse,
    Icons.not_interested,
  ];

  static final _labels = [
    LocaleKeys.book_status_finished,
    LocaleKeys.book_status_in_progress,
    LocaleKeys.book_status_for_later,
    LocaleKeys.book_status_unfinished,
  ];

  void _setStatus(BuildContext context, BookStatus status) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<EditBookCubit>().setStatus(status);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) => p.status != c.status,
      builder: (context, state) {
        final selected = _statuses.indexOf(state.status);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(cornerRadius),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Constants.formHeight,
              ),
              child: IntrinsicHeight(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildIndicator(context, selected),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _statuses.length; i++)
                          Expanded(
                            child: _buildSegment(context, i, i == selected),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIndicator(BuildContext context, int selected) {
    return AnimatedOpacity(
      opacity: selected < 0 ? 0 : 1,
      duration: context.motion(AppMotion.short),
      child: AnimatedAlign(
        alignment: AlignmentDirectional(
          selected < 0 ? -1 : -1 + 2 * selected / (_statuses.length - 1),
          0,
        ),
        duration: animDuration,
        curve: AppMotion.standard,
        child: FractionallySizedBox(
          widthFactor: 1 / _statuses.length,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(cornerRadius),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegment(BuildContext context, int index, bool isSelected) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      selected: isSelected,
      child: InkWell(
        onTap: () => _setStatus(context, _statuses[index]),
        borderRadius: BorderRadius.circular(cornerRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(
              end: isSelected
                  ? colorScheme.onPrimary
                  : colorScheme.onSurfaceVariant.withAlpha(170),
            ),
            duration: animDuration,
            curve: AppMotion.standard,
            builder: (context, color, _) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BookStatusIcon(
                    status: _statuses[index],
                    icon: _icons[index],
                    color: color,
                    isSelected: isSelected,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _labels[index].tr(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 14 / 12,
                      fontWeight: isSelected ? FontWeight.bold : null,
                      color: color,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
