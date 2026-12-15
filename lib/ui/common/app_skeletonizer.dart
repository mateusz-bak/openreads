import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:skeletonizer/skeletonizer.dart';

class AppSkeletonizer extends StatelessWidget {
  const AppSkeletonizer({
    super.key,
    required this.child,
    this.zone = false,
    this.shimmer = true,
    this.containersColor,
  });

  final Widget child;
  final bool zone;
  final bool shimmer;
  final Color? containersColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final PaintingEffect effect = context.reduceMotion || !shimmer
        ? SolidColorEffect(color: colorScheme.surfaceContainerHighest)
        : ShimmerEffect(
            baseColor: colorScheme.surfaceContainerHighest,
            highlightColor: colorScheme.surfaceContainerLow,
          );

    return zone
        ? Skeletonizer.zone(
            effect: effect,
            containersColor: containersColor,
            child: child,
          )
        : Skeletonizer(
            effect: effect,
            containersColor: containersColor,
            child: child,
          );
  }
}
