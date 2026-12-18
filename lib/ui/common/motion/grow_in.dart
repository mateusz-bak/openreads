import 'package:flutter/widgets.dart';
import 'package:openreads/core/themes/app_motion.dart';

class GrowIn extends StatefulWidget {
  const GrowIn({
    super.key,
    required this.child,
    this.scale = 0.92,
    this.alignment = Alignment.bottomCenter,
  });

  final Widget child;
  final double scale;
  final Alignment alignment;

  @override
  State<GrowIn> createState() => _GrowInState();
}

class _GrowInState extends State<GrowIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
  );
  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: widget.scale,
    end: 1,
  ).animate(_animation);

  bool _isStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // started here and not in initState, the duration depends on MediaQuery
    if (_isStarted) return;
    _isStarted = true;
    _controller.duration = context.motion(AppMotion.medium);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: ScaleTransition(
        scale: _scale,
        alignment: widget.alignment,
        child: widget.child,
      ),
    );
  }
}
