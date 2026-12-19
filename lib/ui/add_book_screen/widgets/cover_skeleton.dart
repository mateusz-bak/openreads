import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/add_book_screen/widgets/cover_view_edit.dart';
import 'package:openreads/ui/common/app_skeletonizer.dart';
import 'package:skeletonizer/skeletonizer.dart';

class CoverSkeleton extends StatelessWidget {
  const CoverSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // same size as CoverViewEdit, so the form does not jump
    return AppSkeletonizer(
      zone: true,
      child: Bone(
        width: CoverViewEdit.width,
        height: CoverViewEdit.height,
        uniRadius: cornerRadius,
      ),
    );
  }
}
