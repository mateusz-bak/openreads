import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/ui/common/blur_hash_background.dart';

class CoverBackground extends StatelessWidget {
  const CoverBackground({
    super.key,
    required this.blurHash,
    this.fadeIn = true,
  });

  final String blurHash;
  final bool fadeIn;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fadeIn ? 0 : 1, end: 1),
      duration: context.motion(AppMotion.extraLong),
      curve: Curves.easeInOut,
      builder: (context, opacity, child) => Opacity(
        opacity: opacity,
        child: child,
      ),
      child: BlurHashBackground(blurHash: blurHash),
    );
  }
}
