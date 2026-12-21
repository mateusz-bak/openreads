import 'dart:math';

import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_motion.dart';

class BookStatusIcon extends StatefulWidget {
  const BookStatusIcon({
    super.key,
    required this.status,
    required this.icon,
    required this.color,
    required this.isSelected,
  });

  final BookStatus status;
  final IconData icon;
  final Color? color;
  final bool isSelected;

  @override
  State<BookStatusIcon> createState() => _BookStatusIconState();
}

class _BookStatusIconState extends State<BookStatusIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;

  static const _delay = Durations.short2;

  static final _pop = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.18), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.18, end: 1), weight: 40),
  ]);

  static final _halfTurn = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: -pi, end: pi / 9), weight: 70),
    TweenSequenceItem(tween: Tween(begin: pi / 9, end: 0), weight: 30),
  ]);

  static final _shake = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -4), weight: 1),
    TweenSequenceItem(tween: Tween(begin: -4, end: 4), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 4, end: -3), weight: 1),
    TweenSequenceItem(tween: Tween(begin: -3, end: 2), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 2, end: 0), weight: 1),
  ]);

  Duration get _duration {
    switch (widget.status) {
      case BookStatus.inProgress:
        return Durations.long2;
      case BookStatus.forLater:
        return Durations.long4;
      default:
        return Durations.medium4;
    }
  }

  void _play() {
    if (context.reduceMotion) return;

    final total = _delay + _duration;
    _controller.duration = total;
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        _delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: widget.status == BookStatus.unfinished
            ? Curves.linear
            : AppMotion.standard,
      ),
    );
    _controller.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, value: 1);
    _animation = _controller;
  }

  @override
  void didUpdateWidget(BookStatusIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) _play();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(widget.icon, size: 22, color: widget.color);

    return AnimatedBuilder(
      animation: _animation,
      child: icon,
      builder: (context, child) {
        final t = _animation.value;

        switch (widget.status) {
          case BookStatus.read:
            return Transform.scale(scale: _pop.transform(t), child: child);
          case BookStatus.inProgress:
            return Transform.rotate(
                angle: _halfTurn.transform(t), child: child);
          case BookStatus.forLater:
            return _buildSweep(t, child!);
          default:
            return Transform.translate(
              offset: Offset(_shake.transform(t), 0),
              child: child,
            );
        }
      },
    );
  }

  Widget _buildSweep(double t, Widget child) {
    if (t == 1) return child;

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => SweepGradient(
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0, t, t],
        transform: const GradientRotation(-pi / 2),
      ).createShader(bounds),
      child: child,
    );
  }
}
