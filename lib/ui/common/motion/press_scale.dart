import 'package:flutter/widgets.dart';
import 'package:openreads/core/themes/app_motion.dart';

// Shrinks a card a little while it's pressed
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.builder,
    this.scale = 0.97,
  });

  final Widget Function(
    BuildContext context,
    ValueChanged<bool> onHighlightChanged,
  ) builder;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _onHighlightChanged(bool pressed) {
    if (pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? widget.scale : 1,
      duration: context.motion(AppMotion.short),
      curve: _pressed ? AppMotion.standard : Curves.easeOutBack,
      child: widget.builder(context, _onHighlightChanged),
    );
  }
}
