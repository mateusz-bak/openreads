import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

class CoverSkeleton extends StatelessWidget {
  const CoverSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // same size as CoverViewEdit, so the form does not jump
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AspectRatio(
        aspectRatio: 1.2,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: AppSkeletonizer(
                zone: true,
                child: Bone(
                  width: double.infinity,
                  height: double.infinity,
                  uniRadius: cornerRadius,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
