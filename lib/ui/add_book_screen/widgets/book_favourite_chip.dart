import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/motion/spark_burst.dart';

class BookFavouriteChip extends StatefulWidget {
  const BookFavouriteChip({super.key});

  @override
  State<BookFavouriteChip> createState() => _BookFavouriteChipState();
}

class _BookFavouriteChipState extends State<BookFavouriteChip>
    with SingleTickerProviderStateMixin {
  final _heartKey = GlobalKey();
  late final AnimationController _controller = AnimationController(
    vsync: this,
  );
  bool _turnedOn = false;

  static final _pop = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.4), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.4, end: 0.88), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 0.88, end: 1), weight: 35),
  ]);
  static final _dip = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 0.72), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 0.72, end: 1), weight: 60),
  ]);

  void _toggle(bool favourite) {
    FocusManager.instance.primaryFocus?.unfocus();

    _turnedOn = !favourite;
    context.read<EditBookCubit>().setFavourite(_turnedOn);

    _controller.duration = context.motion(
      _turnedOn ? AppMotion.long : AppMotion.short,
    );
    _controller.forward(from: 0);

    final heartContext = _heartKey.currentContext;
    if (_turnedOn && heartContext != null) {
      launchSparkBurst(heartContext, small: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) => p.favourite != c.favourite,
      builder: (context, book) {
        final favourite = book.favourite;

        return Semantics(
          toggled: favourite,
          child: AnimatedContainer(
            duration: context.motion(AppMotion.short),
            curve: AppMotion.standard,
            constraints: const BoxConstraints(minHeight: 32),
            decoration: BoxDecoration(
              color: favourite
                  ? colorScheme.secondaryContainer
                  : Colors.transparent,
              border: Border.all(
                color: favourite
                    ? colorScheme.secondaryContainer
                    : colorScheme.outline,
              ),
              borderRadius: BorderRadius.circular(cornerRadius),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => _toggle(favourite),
                borderRadius: BorderRadius.circular(cornerRadius),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildHeart(colorScheme, favourite),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          LocaleKeys.favourite.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: favourite
                                ? colorScheme.onSecondaryContainer
                                : colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeart(ColorScheme colorScheme, bool favourite) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: (_turnedOn ? _pop : _dip).evaluate(_controller),
        child: child,
      ),
      child: Icon(
        favourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        key: _heartKey,
        size: 18,
        color: favourite ? colorScheme.primary : colorScheme.outline,
      ),
    );
  }
}
