import 'package:flutter/material.dart';

class AppMotion {
  static const Duration short = Durations.short4;
  static const Duration medium = Durations.medium2;
  static const Duration long = Durations.long2;
  static const Duration extraLong = Durations.extralong4;

  static const Curve enter = Easing.emphasizedDecelerate;
  static const Curve standard = Easing.standard;
}

extension MotionContext on BuildContext {
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;

  // zero when remove animations enabled
  Duration motion(Duration duration) {
    return reduceMotion ? Duration.zero : duration;
  }
}
