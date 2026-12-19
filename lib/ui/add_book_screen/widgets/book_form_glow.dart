import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/blur_hash_background.dart';

class BookFormGlow extends StatelessWidget {
  const BookFormGlow({
    super.key,
    this.fadeIn = true,
  });

  final bool fadeIn;

  static double _fade(double x, double y) {
    final down = y < 0.3 ? 1.0 : 1 - (y - 0.3) / 0.7;
    final across = x < 0.35 ? 1.0 : 1 - (x - 0.35) / 0.65 * 0.65;

    return down * across;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditBookCubit, Book>(
      buildWhen: (p, c) => p.blurHash != c.blurHash,
      builder: (context, book) {
        if (book.blurHash == null) return const SizedBox();

        return IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: fadeIn ? 0 : 1, end: 1),
            duration: context.motion(AppMotion.extraLong),
            curve: Curves.easeInOut,
            builder: (context, opacity, child) => Opacity(
              opacity: opacity,
              child: child,
            ),
            child: BlurHashBackground(
              blurHash: book.blurHash!,
              opacity: 0.6,
              fade: _fade,
            ),
          ),
        );
      },
    );
  }
}
