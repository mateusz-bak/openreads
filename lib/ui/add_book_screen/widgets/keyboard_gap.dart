import 'package:flutter/widgets.dart';

import 'package:openreads/core/themes/app_motion.dart';

// holds the space of a closing keyboard and then shrinks, so the form
// glides back instead of jumping when it was scrolled near the end
class KeyboardGap extends StatefulWidget {
  const KeyboardGap({super.key});

  @override
  State<KeyboardGap> createState() => _KeyboardGapState();
}

class _KeyboardGapState extends State<KeyboardGap>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );

  double _keyboardHeight = 0;
  double _startHeight = 0;

  double get _height => _startHeight * (1 - _controller.value);

  double _getKeyboardHeight() {
    final view = View.of(context);

    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  @override
  void didChangeMetrics() {
    final keyboardHeight = _getKeyboardHeight();

    if (keyboardHeight < _keyboardHeight) {
      _startHeight = _height + _keyboardHeight - keyboardHeight;
      _controller.duration = context.motion(AppMotion.medium);
      _controller.forward(from: 0);
    }

    _keyboardHeight = keyboardHeight;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboardHeight = _getKeyboardHeight();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => SizedBox(height: _height),
    );
  }
}
