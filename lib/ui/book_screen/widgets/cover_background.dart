import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/blur_hash_background.dart';

class CoverBackground extends StatelessWidget {
  const CoverBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CurrentBookCubit, Book>(
      buildWhen: (previous, current) {
        return previous.blurHash != current.blurHash;
      },
      builder: (context, state) {
        if (state.blurHash == null) return const SizedBox();

        return SizedBox(
          width: MediaQuery.of(context).size.width,
          height: (MediaQuery.of(context).size.height / 2.5) +
              MediaQuery.of(context).padding.top +
              20,
          // a soft glow around the cover, fading in while the page opens
          child: FadeTransition(
            opacity:
                ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const RadialGradient(
                radius: 0.75,
                colors: [Colors.white, Colors.transparent],
                stops: [0.2, 1],
              ).createShader(bounds),
              child: BlurHashBackground(
                blurHash: state.blurHash!,
                opacity: 0.8,
              ),
            ),
          ),
        );
      },
    );
  }
}
